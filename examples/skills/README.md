# Skills

Source: see [../docs/sources.md](../../docs/sources.md) and the "Source:" line at the top of each `SKILL.md`.

Cleaned copies of the skills I use. Copy a folder into `~/.claude/skills/` to install it.

| Folder | What changed from my copy |
|---|---|
| `council/` | Nothing. It had no project details in it. |
| `santi-voice/` | I translated the instructions to English. The examples stay in Spanish because the skill writes Spanish, and people's names became `<name>`. It is my voice, so use it as a pattern for your own. |
| `video-insights/` | Project names, the plugin path and my machine's setup became placeholders. It needs the [claude-video](https://github.com/bradautomates/claude-video) plugin, which provides the `watch` skill. |
| `humanizer/` | Nothing but the "Source:" line. It is [blader/humanizer](https://github.com/blader/humanizer) by Siqi Chen, MIT, and its LICENSE file comes with it. |

The cmux skills come from [manaflow-ai/cmux-skills](https://github.com/manaflow-ai/cmux-skills), and the built-in code-review and security-review skills come with Claude Code. [../docs/skills.md](../../docs/skills.md) covers all of them.
