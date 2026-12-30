package config

import (
	"os"
	"path/filepath"
	"reflect"
	"testing"
)

func TestFindAndLoadConfigReadsApplyBootstrapTargets(t *testing.T) {
	rootDir := t.TempDir()
	configPath := filepath.Join(rootDir, DefaultConfigFileName)
	configData := []byte("apply_bootstrap_targets:\n  - module.arr.docker_container.radarr\n")
	if err := os.WriteFile(configPath, configData, 0600); err != nil {
		t.Fatal(err)
	}

	cfg, err := FindAndLoadConfig(configPath, "")
	if err != nil {
		t.Fatalf("unexpected error loading config: %v", err)
	}

	expected := []string{"module.arr.docker_container.radarr"}
	if !reflect.DeepEqual(cfg.ApplyBootstrapTargets, expected) {
		t.Fatalf("expected bootstrap targets %v, got %v", expected, cfg.ApplyBootstrapTargets)
	}
}
