#!/bin/bash
#
# OpenClaw Feishu Agent Configuration Script
# Configure independent Feishu bot for a specific OpenClaw agent
#

set -e

CONFIG_FILE="${HOME}/.openclaw/openclaw.json"
BACKUP_FILE="${HOME}/.openclaw/openclaw.json.bak.$(date +%Y%m%d_%H%M%S)"
TMP_FILE="${CONFIG_FILE}.tmp"

# Colors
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

# Check dependencies
check_dependencies() {
    if ! command -v openclaw &> /dev/null; then
        print_error "OpenClaw is not installed or not in PATH"
        exit 1
    fi

    if ! command -v jq &> /dev/null; then
        print_error "jq is not installed"
        echo "Ubuntu/Debian: sudo apt-get install jq"
        echo "macOS: brew install jq"
        exit 1
    fi

    if [[ ! -f "$CONFIG_FILE" ]]; then
        print_error "OpenClaw config file not found: $CONFIG_FILE"
        exit 1
    fi
}

# Backup config
backup_config() {
    cp "$CONFIG_FILE" "$BACKUP_FILE"
    print_info "Config file backed up to: $BACKUP_FILE"
}

# Validate agent name
validate_agent_name() {
    local agent_name="$1"

    if [[ -z "$agent_name" ]]; then
        print_error "Agent name cannot be empty"
        exit 1
    fi

    if [[ "$agent_name" == "default" ]]; then
        print_error "Agent name cannot be 'default' (reserved name)"
        exit 1
    fi

    if [[ ! "$agent_name" =~ ^[a-zA-Z0-9_-]+$ ]]; then
        print_error "Agent name can only contain letters, numbers, underscores and hyphens"
        exit 1
    fi
}

# Validate Feishu credentials
validate_feishu_credentials() {
    local app_id="$1"
    local app_secret="$2"

    if [[ -z "$app_id" ]]; then
        print_error "Feishu App ID cannot be empty"
        exit 1
    fi

    if [[ ! "$app_id" =~ ^cli_[a-zA-Z0-9]+$ ]]; then
        print_warning "App ID format seems incorrect, should start with cli_"
    fi

    if [[ -z "$app_secret" ]]; then
        print_error "Feishu App Secret cannot be empty"
        exit 1
    fi
}

# Ensure feishu channel structure exists
ensure_feishu_structure() {
    jq '
        .channels.feishu = (.channels.feishu // {})
        | .channels.feishu.accounts = (.channels.feishu.accounts // {})
        | .channels.feishu.connectionMode = (.channels.feishu.connectionMode // "websocket")
    ' "$CONFIG_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CONFIG_FILE"
}

# Add Feishu account
add_feishu_account() {
    local agent_name="$1"
    local app_id="$2"
    local app_secret="$3"

    # Check if account already exists
    local existing
    existing=$(jq --arg agent "$agent_name" \
       '.channels.feishu.accounts | has($agent)' "$CONFIG_FILE")

    if [[ "$existing" == "true" ]]; then
        print_warning "Account '$agent_name' already exists, updating credentials only"
        jq --arg agent "$agent_name" \
           --arg appId "$app_id" \
           --arg appSecret "$app_secret" \
           '.channels.feishu.accounts[$agent].appId = $appId
            | .channels.feishu.accounts[$agent].appSecret = $appSecret' \
           "$CONFIG_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CONFIG_FILE"
    else
        print_info "Adding Feishu account configuration..."
        jq --arg agent "$agent_name" \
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

    print_success "Feishu account configuration added"
}

# Set default account if not set
set_default_account() {
    local agent_name="$1"

    local current_default
    current_default=$(jq -r '.channels.feishu.defaultAccount // empty' "$CONFIG_FILE")

    if [[ -z "$current_default" ]]; then
        print_info "Setting default account to: $agent_name"
        jq --arg agent "$agent_name" \
           '.channels.feishu.defaultAccount = $agent' \
           "$CONFIG_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CONFIG_FILE"
    else
        print_info "Default account already set to: $current_default"
    fi
}

# Add binding
add_binding() {
    local agent_name="$1"

    print_info "Checking binding configuration..."

    # Check if binding already exists
    local existing_binding
    existing_binding=$(jq --arg agent "$agent_name" \
       '.bindings // [] | map(select(.agentId == $agent and .match.channel == "feishu")) | length' \
       "$CONFIG_FILE")

    if [[ "$existing_binding" -gt 0 ]]; then
        print_warning "Binding already exists, skipping"
        return
    fi

    print_info "Adding binding configuration..."

    jq --arg agent "$agent_name" \
       '.bindings = (.bindings // []) + [{
           "agentId": $agent,
           "match": {
               "channel": "feishu",
               "accountId": $agent
           }
       }]' \
       "$CONFIG_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CONFIG_FILE"

    print_success "Binding configuration added"
}

# Restart gateway
restart_gateway() {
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

# Verify configuration
verify_config() {
    local agent_name="$1"

    print_info "Verifying configuration..."

    # Check account exists
    local account_exists
    account_exists=$(jq --arg agent "$agent_name" \
       '.channels.feishu.accounts | has($agent)' \
       "$CONFIG_FILE")

    if [[ "$account_exists" != "true" ]]; then
        print_error "Account configuration not found"
        exit 1
    fi

    # Check binding exists
    local binding_exists
    binding_exists=$(jq --arg agent "$agent_name" \
       '.bindings // [] | map(select(.agentId == $agent)) | length' \
       "$CONFIG_FILE")

    if [[ "$binding_exists" -eq 0 ]]; then
        print_error "Binding configuration not found"
        exit 1
    fi

    print_success "Configuration verified"
}

# Show summary
show_summary() {
    local agent_name="$1"
    local app_id="$2"

    echo ""
    echo "========================================"
    echo "      Configuration Complete"
    echo "========================================"
    echo ""
    echo "Agent Name: $agent_name"
    echo "Feishu App ID: $app_id"
    echo ""
    echo "Config File: $CONFIG_FILE"
    echo "Backup File: $BACKUP_FILE"
    echo ""
    echo "Next Steps:"
    echo "1. Find the bot in Feishu"
    echo "2. Send any message (e.g., 'Hello')"
    echo "3. After getting the pairing code, run:"
    echo "   openclaw pairing approve feishu <pairing_code>"
    echo ""
    echo "View Logs:"
    echo "   openclaw logs --follow"
    echo ""
    echo "Verify Configuration:"
    echo "   openclaw config get channels.feishu.accounts.$agent_name"
    echo ""
    echo "========================================"
}

# Main function
main() {
    echo "========================================"
    echo "  OpenClaw Feishu Agent Config Tool"
    echo "========================================"
    echo ""

    check_dependencies

    # Get parameters
    local agent_name="$1"
    local app_id="$2"
    local app_secret="$3"

    # Interactive input
    if [[ -z "$agent_name" ]]; then
        read -rp "Enter Agent name: " agent_name
    fi

    if [[ -z "$app_id" ]]; then
        read -rp "Enter Feishu App ID (e.g., cli_xxxxxxxxxxxx): " app_id
    fi

    if [[ -z "$app_secret" ]]; then
        read -rsp "Enter Feishu App Secret: " app_secret
        echo ""
    fi

    # Validate
    validate_agent_name "$agent_name"
    validate_feishu_credentials "$app_id" "$app_secret"

    echo ""
    print_info "Starting configuration..."
    print_info "Agent: $agent_name"
    print_info "App ID: $app_id"

    # Backup
    backup_config

    # Ensure feishu channel structure
    ensure_feishu_structure

    # Add config
    add_feishu_account "$agent_name" "$app_id" "$app_secret"
    set_default_account "$agent_name"
    add_binding "$agent_name"

    # Verify
    verify_config "$agent_name"

    # Restart
    restart_gateway

    # Show summary
    show_summary "$agent_name" "$app_id"
}

main "$@"
