# OpenClaw Feishu Agent Config

A tool to configure independent Feishu (Lark) bots for specific OpenClaw agents without affecting other agents.

## Problem Solved

When configuring OpenClaw Feishu plugin, we encountered these issues:

1. **Global config conflict**: Directly setting `channels.feishu.appId` overrides all accounts
2. **`default` account trap**: Using `default` as account name prevents WebSocket from starting
3. **Multi-agent management difficulty**: Manually editing JSON is error-prone
4. **Missing bindings**: Easy to forget adding `bindings` configuration

## Design Principles

1. **Agent name = Account name**: Each agent uses its own name as the Feishu account name
2. **No `default` name**: Avoid reserved names
3. **Auto-binding**: Automatically add agent to Feishu account bindings
4. **Config isolation**: Each agent has completely independent configuration

## Quick Start

### 1. Install

```bash
cd openclaw-feishu-agent-config
./install.sh
```

### 2. Configure Single Agent

**Interactive:**
```bash
oc-feishu-config
# Follow prompts to enter Agent name, App ID, App Secret
```

**Command line:**
```bash
oc-feishu-config backend-engineer cli_xxxxxxxxxxxx your_app_secret_here
```

### 3. Batch Configuration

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

### 4. Complete Pairing

The script will automatically restart the gateway. Then:

1. Find the corresponding bot in Feishu
2. Send any message (e.g., "Hello")
3. After getting the pairing code, run:
   ```bash
   openclaw pairing approve feishu <pairing_code>
   ```

## Configuration Example

After configuration, the relevant part of `~/.openclaw/openclaw.json`:

```json
{
  "channels": {
    "feishu": {
      "defaultAccount": "main",
      "connectionMode": "websocket",
      "accounts": {
        "main": {
          "appId": "cli_xxxxxxxxxxxx",
          "appSecret": "xxx",
          "domain": "feishu",
          "enabled": true,
          "dmPolicy": "open",
          "allowFrom": ["*"],
          "agent": "main"
        },
        "backend-engineer": {
          "appId": "cli_yyyyyyyyyyyy",
          "appSecret": "xxx",
          "domain": "feishu",
          "enabled": true,
          "dmPolicy": "open",
          "allowFrom": ["*"],
          "agent": "backend-engineer"
        }
      }
    }
  },
  "bindings": [
    {
      "agentId": "main",
      "match": { "channel": "feishu", "accountId": "main" }
    },
    {
      "agentId": "backend-engineer",
      "match": { "channel": "feishu", "accountId": "backend-engineer" }
    }
  ]
}
```

## Verification

```bash
# View all Feishu accounts
openclaw config get channels.feishu.accounts

# View bindings
openclaw config get bindings

# View WebSocket connections
openclaw logs | grep -E "(WebSocket|starting feishu)"

# Should see: feishu[main], feishu[backend-engineer], etc.
```

## Troubleshooting

### WebSocket Not Starting

```bash
# Check logs
openclaw logs | grep -i "error\|fail"

# Confirm account name is not default
cat ~/.openclaw/openclaw.json | jq '.channels.feishu.accounts | keys'
```

### Messages Not Delivered

1. Check Feishu backend event subscription (long connection mode)
2. Ensure app is published
3. Check pairing status: `openclaw pairing list feishu`

### Config Conflict

```bash
# View backups
cd ~/.openclaw
ls -la openclaw.json.bak*

# Restore config
cp openclaw.json.bak.xxx openclaw.json
openclaw gateway restart
```

## Advanced Usage

### Enable Streaming

```bash
openclaw config set channels.feishu.accounts.<agent-name>.streaming true
```

### Set Group Chat Policy

```bash
# Require @mention
openclaw config set channels.feishu.accounts.<agent-name>.requireMention true --json

# No @mention required for specific group
openclaw config set channels.feishu.groups.<group-id>.requireMention false --json
```

## Files

| File | Description |
|------|-------------|
| `oc-feishu-config.sh` | Single agent config script |
| `oc-feishu-batch.sh` | Batch config script |
| `install.sh` | Installation script |
| `example-config.json` | Batch config example |

## Dependencies

- `openclaw` CLI tool
- `jq` JSON processing tool

## License

MIT
