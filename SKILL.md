# OpenClaw Feishu Agent Configuration

Automated tool for configuring independent Feishu (Lark) bots for specific OpenClaw agents without affecting other agents' configurations.

## Use Cases

- Add independent Feishu bot for a new OpenClaw agent
- Replace Feishu bot for an existing agent
- Manage multiple agents with multiple Feishu bots

## Prerequisites

1. OpenClaw installed and running
2. Official Feishu plugin installed (`@larksuite/openclaw-lark`)
3. Feishu Open Platform enterprise app created with App ID and App Secret
4. Event subscription configured in Feishu backend (long connection mode)

## Installation

```bash
git clone https://github.com/yourusername/openclaw-feishu-agent-config.git
cd openclaw-feishu-agent-config
./install.sh
```

## Usage

### Single Agent Configuration

**Interactive mode:**
```bash
oc-feishu-config
# Follow prompts to enter Agent name, App ID, App Secret
```

**Command line mode:**
```bash
oc-feishu-config backend-engineer cli_xxxxxxxxxxxx your_app_secret_here
```

### Batch Configuration

Create `agents.json`:
```json
{
  "agents": [
    {
      "name": "backend-engineer",
      "appId": "cli_a933a4217fb89cb5",
      "appSecret": "your_app_secret_here"
    },
    {
      "name": "frontend-developer",
      "appId": "cli_b1234567890abc",
      "appSecret": "your_app_secret_here"
    }
  ]
}
```

Run:
```bash
oc-feishu-batch agents.json
```

## How It Works

The script modifies `~/.openclaw/openclaw.json` with the following changes:

### 1. Add Feishu Account

Adds to `channels.feishu.accounts`:

```json
{
  "channels": {
    "feishu": {
      "accounts": {
        "backend-engineer": {
          "appId": "cli_xxxxxxxxxxxx",
          "appSecret": "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
          "domain": "feishu",
          "enabled": true,
          "dmPolicy": "open",
          "allowFrom": ["*"],
          "agent": "backend-engineer"
        }
      }
    }
  }
}
```

### 2. Add Agent Binding

Adds to `bindings`:

```json
{
  "bindings": [
    {
      "agentId": "backend-engineer",
      "match": {
        "channel": "feishu",
        "accountId": "backend-engineer"
      }
    }
  ]
}
```

### 3. Set Default Account (first time only)

Sets `channels.feishu.defaultAccount` to the first configured account if not already set.

## Post-Configuration Steps

The script automatically restarts the OpenClaw gateway to apply changes.

Then complete pairing authorization:

1. Find the corresponding bot in Feishu
2. Send any message (e.g., "Hello")
3. After receiving the pairing code, run:
   ```bash
   openclaw pairing approve feishu <pairing_code>
   ```

## Verification

```bash
# View Feishu accounts
openclaw config get channels.feishu.accounts

# View bindings
openclaw config get bindings

# Check pairing status
openclaw pairing list feishu

# View logs
openclaw logs --follow
```

## Advanced Configuration

### Enable Streaming

```bash
openclaw config set channels.feishu.accounts.<agent-name>.streaming true
```

### Set Group Reply Mode

```bash
# Require @mention
openclaw config set channels.feishu.accounts.<agent-name>.requireMention true --json

# Reply to all messages without @mention
openclaw config set channels.feishu.accounts.<agent-name>.requireMention false --json
```

### Enable Thread Context Isolation

```bash
openclaw config set channels.feishu.accounts.<agent-name>.threadSession true
```

## Troubleshooting

### WebSocket Not Starting

Check logs:
```bash
openclaw logs | grep -E "(starting feishu|WebSocket)"
```

If `feishu[<agent-name>]` is not shown, possible causes:
- Account name is a reserved word (e.g., `default`)
- `enabled` field is false
- `agent` field is not set or incorrect

### Messages Not Delivered

1. Check Feishu backend event subscription:
   - Ensure "long connection" mode is enabled
   - Ensure `im.message.receive_v1` event is added
   - Ensure app is published

2. Check pairing status:
   ```bash
   openclaw pairing list feishu
   ```

3. If "No pending feishu pairing requests" is shown, pairing is complete. Try resending the message.

### Configuration Conflict

If multiple agents use the same account name, they will overwrite each other. Ensure each agent has a unique account name.

## Important Notes

1. **Unique Account Names**: Each agent's Feishu account name must be unique. Use the agent name as the account name.
2. **Do not use `default`**: `default` is a reserved name; OpenClaw will not start WebSocket for it.
3. **Config Backup**: The script automatically backs up `openclaw.json` to `openclaw.json.bak`
4. **Gateway Restart**: Configuration changes require gateway restart to take effect

## Related Commands

```bash
# View current config
cat ~/.openclaw/openclaw.json | jq '.channels.feishu.accounts'

# View bindings
cat ~/.openclaw/openclaw.json | jq '.bindings'

# Restart gateway
openclaw gateway restart

# Check gateway status
openclaw gateway status

# Feishu diagnosis
openclaw doctor | grep -i feishu
```

## Example Scenarios

### Scenario 1: Configure Feishu for New Agent

```bash
# Create new agent
openclaw agents create my-new-agent

# Configure Feishu
oc-feishu-config my-new-agent cli_xxxxxxxxxxxx xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx

# Complete pairing in Feishu
```

### Scenario 2: Different Bots for Different Teams

```bash
# Backend team
oc-feishu-config backend-team cli_backend_appid secret_backend

# Frontend team
oc-feishu-config frontend-team cli_frontend_appid secret_frontend

# Product team
oc-feishu-config product-team cli_product_appid secret_product
```

### Scenario 3: Replace Feishu Bot

```bash
# Reconfigure to replace old config
oc-feishu-config existing-agent cli_new_appid secret_new
```
