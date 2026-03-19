#!/bin/bash
#
# OpenClaw Feishu Agent Batch Configuration Script
# Configure multiple Feishu bots from a JSON file
#

set -e

CONFIG_FILE="${HOME}/.openclaw/openclaw.json"
BACKUP_FILE="${HOME}/.openclaw/openclaw.json.bak.$(date +%Y%m%d_%H%M%S)"
TMP_FILE="${CONFIG_FILE}.tmp"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Cleanup temp file on exit
cleanup() {
    rm -f "$TMP_FILE"
}
trap cleanup EXIT

usage() {
    echo "Usage: $0 <config-file.json>"
    echo ""
    echo "Config file format:"
    echo '{'
    echo '  "agents": ['
    echo '    {'
    echo '      "name": "agent-name",'
    echo '      "appId": "cli_xxxxxxxxxxxx",'
    echo '      "appSecret": "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"'
    echo '    }'
    echo '  ]'
    echo '}'
    exit 1
}

check_dependencies() {
    if ! command -v openclaw &> /dev/null; then
        print_error "OpenClaw is not installed or not in PATH"
        exit 1
    fi

    if ! command -v jq &> /dev/null; then
        print_error "jq is not installed"
        exit 1
    fi

    if [[ ! -f "$CONFIG_FILE" ]]; then
        print_error "OpenClaw config file not found"
        exit 1
    fi
}

validate_config_file() {
    local config_file="$1"

    if [[ ! -f "$config_file" ]]; then
        print_error "Config file not found: $config_file"
        exit 1
    fi

    if ! jq empty "$config_file" 2>/dev/null; then
        print_error "Config file is not valid JSON"
        exit 1
    fi

    local agent_count
    agent_count=$(jq '.agents | length' "$config_file")

    if [[ "$agent_count" -eq 0 ]]; then
        print_error "No agents found in config file"
        exit 1
    fi

    print_info "Found $agent_count agent configuration(s)"
}

backup_config() {
    cp "$CONFIG_FILE" "$BACKUP_FILE"
    print_info "Config file backed up to: $BACKUP_FILE"
}

# Ensure feishu channel structure exists
ensure_feishu_structure() {
    jq '
        .channels.feishu = (.channels.feishu // {})
        | .channels.feishu.accounts = (.channels.feishu.accounts // {})
        | .channels.feishu.connectionMode = (.channels.feishu.connectionMode // "websocket")
    ' "$CONFIG_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CONFIG_FILE"
}

process_agent() {
    local name="$1"
    local app_id="$2"
    local app_secret="$3"
    local index="$4"
    local total="$5"

    echo ""
    print_info "[$index/$total] Configuring Agent: $name"

    # Validate
    if [[ -z "$name" || "$name" == "null" ]]; then
        print_error "Agent name cannot be empty, skipping"
        return 1
    fi

    if [[ "$name" == "default" ]]; then
        print_error "Agent name cannot be 'default', skipping"
        return 1
    fi

    if [[ ! "$name" =~ ^[a-zA-Z0-9_-]+$ ]]; then
        print_error "Agent name '$name' contains invalid characters, skipping"
        return 1
    fi

    if [[ -z "$app_id" || "$app_id" == "null" ]]; then
        print_error "App ID cannot be empty, skipping"
        return 1
    fi

    if [[ -z "$app_secret" || "$app_secret" == "null" ]]; then
        print_error "App Secret cannot be empty, skipping"
        return 1
    fi

    # Add or update account
    local existing
    existing=$(jq --arg agent "$name" \
       '.channels.feishu.accounts | has($agent)' "$CONFIG_FILE")

    if [[ "$existing" == "true" ]]; then
        print_warning "Account '$name' already exists, updating credentials only"
        jq --arg agent "$name" \
           --arg appId "$app_id" \
           --arg appSecret "$app_secret" \
           '.channels.feishu.accounts[$agent].appId = $appId
            | .channels.feishu.accounts[$agent].appSecret = $appSecret' \
           "$CONFIG_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CONFIG_FILE"
    else
        jq --arg agent "$name" \
           --arg appId "$app_id" \
           --arg appSecret "$app_secret" \
           '
           .channels.feishu.accounts[$agent] = {
               "appId": $appId,
               "appSecret": $appSecret,
               "domain": "feishu",
               "enabled": true,
               "dmPolicy": "open",
               "allowFrom": ["*"],
               "agent": $agent
           }
           ' "$CONFIG_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CONFIG_FILE"
    fi

    # Check and add binding
    local binding_exists
    binding_exists=$(jq --arg agent "$name" \
       '.bindings // [] | map(select(.agentId == $agent and .match.channel == "feishu")) | length' \
       "$CONFIG_FILE")

    if [[ "$binding_exists" -eq 0 ]]; then
        jq --arg agent "$name" \
           '.bindings = (.bindings // []) + [{
               "agentId": $agent,
               "match": {
                   "channel": "feishu",
                   "accountId": $agent
               }
           }]' \
           "$CONFIG_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CONFIG_FILE"
    fi

    print_success "Agent '$name' configured"
    return 0
}

set_first_as_default() {
    local first_agent="$1"

    local current_default
    current_default=$(jq -r '.channels.feishu.defaultAccount // empty' "$CONFIG_FILE")

    if [[ -z "$current_default" ]]; then
        print_info "Setting default account to: $first_agent"
        jq --arg agent "$first_agent" \
           '.channels.feishu.defaultAccount = $agent' \
           "$CONFIG_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CONFIG_FILE"
    fi
}

restart_gateway() {
    print_info ""
    print_info "Restarting OpenClaw gateway..."

    local output
    output=$(openclaw gateway restart 2>&1) || {
        print_error "Gateway restart failed"
        echo "$output" | tail -5
        exit 1
    }
    echo "$output" | tail -5
    print_success "Gateway restarted successfully"
}

show_summary() {
    local config_file="$1"
    local success_count="$2"
    local total="$3"

    echo ""
    echo "========================================"
    echo "        Batch Configuration Complete"
    echo "========================================"
    echo ""
    echo "Success: $success_count / $total"
    echo "Config File: $CONFIG_FILE"
    echo "Backup File: $BACKUP_FILE"
    echo ""
    echo "Configured Agents:"

    jq -r '.agents[].name' "$config_file" | while read -r name; do
        echo "  - $name"
    done

    echo ""
    echo "Next Steps:"
    echo "1. Find the bots in Feishu"
    echo "2. Send messages to get pairing codes"
    echo "3. Run: openclaw pairing approve feishu <pairing_code>"
    echo ""
    echo "View all accounts:"
    echo "  openclaw config get channels.feishu.accounts"
    echo ""
    echo "========================================"
}

main() {
    local config_file="${1:-}"

    if [[ -z "$config_file" ]]; then
        usage
    fi

    echo "========================================"
    echo "  OpenClaw Feishu Agent Batch Config"
    echo "========================================"
    echo ""

    check_dependencies
    validate_config_file "$config_file"
    backup_config

    # Ensure feishu channel structure exists
    ensure_feishu_structure

    local total
    total=$(jq '.agents | length' "$config_file")

    local success_count=0
    local first_agent=""

    for ((i=0; i<total; i++)); do
        local name app_id app_secret
        name=$(jq -r ".agents[$i].name" "$config_file")
        app_id=$(jq -r ".agents[$i].appId" "$config_file")
        app_secret=$(jq -r ".agents[$i].appSecret" "$config_file")

        if [[ -z "$first_agent" && "$name" != "null" && "$name" != "default" ]]; then
            first_agent="$name"
        fi

        if process_agent "$name" "$app_id" "$app_secret" "$((i+1))" "$total"; then
            ((success_count++))
        fi
    done

    if [[ -n "$first_agent" ]]; then
        set_first_as_default "$first_agent"
    fi

    restart_gateway
    show_summary "$config_file" "$success_count" "$total"
}

main "$@"
