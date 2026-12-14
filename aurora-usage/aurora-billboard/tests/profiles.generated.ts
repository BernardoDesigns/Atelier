// Generated from aurora-usage/profiles.json. Don't edit by hand.
// Regenerate: bash tests/aurora-profiles/check.sh --write
export default {
  "default": {
    "description": "Everyday lines: 5h heads-up at 75%, 7d at 90%, and a stop at 95% on both",
    "showAt": {
      "5h": 75,
      "7d": 90
    },
    "pauseAt": {
      "5h": 95,
      "7d": 95
    }
  },
  "fable-run": {
    "description": "Multi-day Fable build. Fable caps at 50% of weekly and has no gauge of its own, so 7d warns at 45%",
    "showAt": {
      "5h": 70,
      "7d": 45
    },
    "pauseAt": {
      "5h": 95,
      "7d": 95
    }
  },
  "unattended": {
    "description": "Runs nobody is watching. Sessions pause themselves at 95% on 5h and 7d, before credits, and resume after the reset",
    "showAt": {
      "5h": 75,
      "7d": 90
    },
    "pauseAt": {
      "5h": 95,
      "7d": 95
    }
  }
}
