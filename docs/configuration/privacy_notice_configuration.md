## Configuration Privacy Notice

### Context
- In Settings > Preferences, the AI label categorisation and AI Scribe options say what they send to the AI service of the organisation.
- An operator can link the privacy notice of the deployment under both options, as "How your data is processed". This is optional.

### How to config
In [env.file]:
- To link a privacy notice:
```PRIVACY_NOTICE_URL=https://example.com/privacy```
- To show no link:
```PRIVACY_NOTICE_URL=```
    or remove the key.

Rules:
- Only an absolute `http://` or `https://` URL is accepted. Any other value shows no link and logs a warning.
- Link to the page itself: the `env.file` parser drops a `#fragment` and a `$` inside the value, even in quotes.
- The link opens in a new tab on web and in the browser on Android and iOS.

### Platforms
- Web, Android and iOS. On web, `env.file` is served with the app, so the link can be changed per deployment without a rebuild. The Android and iOS apps read the `env.file` bundled at build time, so the store builds show no link.
