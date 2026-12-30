package runner

import (
	"context"
	"fmt"
	"os"
	"os/exec"
	"os/signal"
	"strings"
	"syscall"

	"nevctl/src/config"
	"nevctl/src/keyring"
	"nevctl/src/template"
)

// Runner manages the lifecycle of running OpenTofu with hydrated secrets.
type Runner struct {
	cfg *config.Config
	kr  keyring.Keyring
}

// NewRunner creates a new Runner.
func NewRunner(cfg *config.Config, kr keyring.Keyring) *Runner {
	return &Runner{
		cfg: cfg,
		kr:  kr,
	}
}

// Execute hydrates templates, runs OpenTofu, and cleans ephemeral secrets.
func (r *Runner) Execute(ctx context.Context, args []string) error {
	binPath, err := exec.LookPath(r.cfg.TofuBinary)
	if err != nil {
		return fmt.Errorf("opentofu binary %q not found in PATH: %w", r.cfg.TofuBinary, err)
	}

	engine := template.NewEngine(r.cfg, r.kr)

	fmt.Fprintln(os.Stderr, "==> Hydrating configuration templates...")
	if err := engine.RenderAll(); err != nil {
		return err
	}

	// Always wipe ephemeral files on exit (normal, error, or signal)
	defer func() {
		if cleanErr := engine.Clean(true); cleanErr != nil {
			fmt.Fprintf(os.Stderr, "Warning: failed to clean ephemeral files: %v\n", cleanErr)
		}
	}()

	commands, err := executionCommands(args, r.cfg.ApplyBootstrapTargets)
	if err != nil {
		return err
	}

	// Intercept signals to forward to child process
	sigChan := make(chan os.Signal, 1)
	signal.Notify(sigChan, os.Interrupt, syscall.SIGTERM)
	defer signal.Stop(sigChan)

	for i, commandArgs := range commands {
		if len(commands) > 1 && i == 0 {
			fmt.Fprintln(os.Stderr, "==> Running configured apply bootstrap...")
		} else {
			commandName := "command"
			if len(commandArgs) > 0 {
				commandName = commandArgs[0]
			}
			fmt.Fprintf(os.Stderr, "==> Running %s %s...\n", r.cfg.TofuBinary, commandName)
		}

		cmd := exec.CommandContext(ctx, binPath, commandArgs...)
		cmd.Dir = r.cfg.RootDir
		cmd.Stdin = os.Stdin
		cmd.Stdout = os.Stdout
		cmd.Stderr = os.Stderr
		cmd.Env = os.Environ()

		if err := cmd.Start(); err != nil {
			return fmt.Errorf("starting %s: %w", r.cfg.TofuBinary, err)
		}

		doneChan := make(chan struct{})
		go func() {
			select {
			case sig := <-sigChan:
				if cmd.Process != nil {
					_ = cmd.Process.Signal(sig)
				}
			case <-doneChan:
			}
		}()

		cmdErr := cmd.Wait()
		close(doneChan)

		if cmdErr != nil {
			return fmt.Errorf("%s failed: %w", r.cfg.TofuBinary, cmdErr)
		}
	}

	return nil
}

func executionCommands(args, bootstrapTargets []string) ([][]string, error) {
	if len(args) == 0 || args[0] != "apply" || len(bootstrapTargets) == 0 {
		return [][]string{args}, nil
	}

	bootstrapArgs := []string{"apply"}
	for i := 1; i < len(args); i++ {
		arg := args[i]
		switch arg {
		case "-destroy", "-refresh-only":
			return [][]string{args}, nil
		case "-target", "--target":
			if i+1 >= len(args) {
				return nil, fmt.Errorf("%s requires a target address", arg)
			}
			i++
			continue
		case "-var", "-var-file", "-lock-timeout", "-parallelism", "-replace":
			if i+1 >= len(args) {
				return nil, fmt.Errorf("%s requires a value", arg)
			}
			bootstrapArgs = append(bootstrapArgs, arg, args[i+1])
			i++
			continue
		}

		if strings.HasPrefix(arg, "-target=") || strings.HasPrefix(arg, "--target=") {
			continue
		}
		if !strings.HasPrefix(arg, "-") {
			return nil, fmt.Errorf("cannot run configured apply bootstrap with saved plan file %q", arg)
		}
		bootstrapArgs = append(bootstrapArgs, arg)
	}

	for _, target := range bootstrapTargets {
		if strings.TrimSpace(target) == "" {
			return nil, fmt.Errorf("apply bootstrap targets must not be empty")
		}
		bootstrapArgs = append(bootstrapArgs, "-target="+target)
	}

	return [][]string{bootstrapArgs, args}, nil
}
