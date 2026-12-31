#!/usr/bin/env nu

const REPO_ROOT = path self .

def main [] {
  ^nu ($REPO_ROOT | path join "scripts" "check.nu")
}
