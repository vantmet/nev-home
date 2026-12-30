package runner

import (
	"context"
	"os"
	"path/filepath"
	"testing"

	"nevctl/src/config"
)

func TestExecuteRunsApplyBootstrapBeforeApply(t *testing.T) {
	rootDir := t.TempDir()
	tofuPath := filepath.Join(rootDir, "tofu")
	if err := os.WriteFile(tofuPath, []byte("#!/bin/sh\nprintf '%s\\n' \"$*\" >> calls\n"), 0755); err != nil {
		t.Fatal(err)
	}

	cfg := &config.Config{
		RootDir:               rootDir,
		TofuBinary:            tofuPath,
		ApplyBootstrapTargets: []string{"module.arr.docker_container.radarr"},
	}
	r := NewRunner(cfg, nil)
	if err := r.Execute(context.Background(), []string{"apply", "-target=module.arr", "-auto-approve"}); err != nil {
		t.Fatalf("unexpected error executing staged apply: %v", err)
	}

	calls, err := os.ReadFile(filepath.Join(rootDir, "calls"))
	if err != nil {
		t.Fatal(err)
	}

	expected := "apply -auto-approve -target=module.arr.docker_container.radarr\napply -target=module.arr -auto-approve\n"
	if string(calls) != expected {
		t.Fatalf("expected calls:\n%s\ngot:\n%s", expected, calls)
	}
}

func TestExecutionCommandsSkipsNonProvisioningApplies(t *testing.T) {
	targets := []string{"module.arr.docker_container.radarr"}
	cases := [][]string{
		{"plan"},
		{"apply", "-destroy"},
		{"apply", "-refresh-only"},
	}

	for _, args := range cases {
		got, err := executionCommands(args, targets)
		if err != nil {
			t.Fatalf("unexpected error for %v: %v", args, err)
		}
		if len(got) != 1 || len(got[0]) != len(args) {
			t.Fatalf("expected one unchanged command for %v, got %v", args, got)
		}
		for i := range args {
			if got[0][i] != args[i] {
				t.Fatalf("expected command %v unchanged, got %v", args, got[0])
			}
		}
	}
}

func TestExecutionCommandsRejectsSavedPlanWithBootstrap(t *testing.T) {
	_, err := executionCommands(
		[]string{"apply", "saved.tfplan"},
		[]string{"module.arr.docker_container.radarr"},
	)
	if err == nil {
		t.Fatal("expected saved plan with bootstrap to be rejected")
	}
}
