# Security

## Report a vulnerability

Please don't open a public issue. Report it in private on GitHub: open the repository's
[Security tab](https://github.com/vimado/vimado/security) and choose **Report a vulnerability**.

The address `vimi@vimado.org` in the commits is not a contact: mail to it may never be read.

Say what an attacker needs (a local process, a web page, a chat model's answer), what they get, and how to
reproduce it. Fixes go to `main` and the next release; older releases don't
get them.

## Where to look

Both of these are off by default:

- **vimado AI** (`ai = true`): a model's `type=lua` answer runs as Lua inside awesome, with your user's rights. Your
  confirmation is the only gate ([docs/ai.md](docs/ai.md#security)). A way around that confirmation is a vulnerability.
- **The MCP socket** (`mcp = true`): an agent can list, move and focus windows and change live config. More tiers, each
  opt-in, add screenshots, notifications, closing windows and starting programs. No tool runs Lua from the agent
  ([docs/mcp.md](docs/mcp.md#what-the-agent-may-do)). Doing more than the allowed tiers, or connecting as another user, is a
  vulnerability.
