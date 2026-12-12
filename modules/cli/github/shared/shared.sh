#!/usr/bin/env bash

function sx::github::check_requirements() {
  sx::require_supported_os
  sx::require 'gh'
  sx::require 'jq'
}
