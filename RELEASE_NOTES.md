# Release Notes

## OpenClaw Feishu Agent Config Tool

### Overview

A tool to configure independent Feishu (Lark) bots for specific OpenClaw agents without affecting other agents' configurations.

### Key Features

- **Agent Isolation**: Each agent has completely independent Feishu configuration
- **Auto-binding**: Automatically creates agent-to-Feishu bindings
- **Safe Defaults**: Prevents common pitfalls (e.g., using reserved name `default`)
- **Config Backup**: Automatically backs up `openclaw.json` before modifications
- **Batch Support**: Configure multiple agents from a JSON file
- **Auto-restart**: Automatically restarts gateway after configuration

### Commands

| Command | Description |
|---------|-------------|
| `oc-feishu-config` | Interactive single agent configuration |
| `oc-feishu-config <agent> <app-id> <secret>` | Command line configuration |
| `oc-feishu-batch <config.json>` | Batch configuration from JSON |

### Installation

```bash
./install.sh
```

### Quick Start

```bash
# Configure single agent
oc-feishu-config my-agent cli_xxxxxxxxxxxx my_secret

# Or batch configure
cat > agents.json << 'EOF'
{
  "agents": [
    {
      "name": "backend",
      "appId": "cli_xxx",
      "appSecret": "secret"
    }
  ]
}
EOF
oc-feishu-batch agents.json
```

### Lessons Learned

1. **Don't use `default` as account name**: OpenClaw won't start WebSocket for it
2. **Each account needs `agent` field**: Links account to specific agent
3. **Binding is required**: Maps agent to Feishu account for message routing
4. **Set `defaultAccount`**: Required when using multiple accounts

### Files

- `oc-feishu-config.sh` - Single agent configuration
- `oc-feishu-batch.sh` - Batch configuration
- `install.sh` - Installation script
- `example-config.json` - Example batch configuration
- `README.md` - User documentation
- `SKILL.md` - AI assistant documentation

### License

MIT
