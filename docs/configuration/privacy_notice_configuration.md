## Configuration Privacy Notice

### Context
- In Settings > Preferences, the AI label categorisation and AI Scribe options say what they send to the AI service of the organisation.
- An operator can link the privacy notice of the deployment under both options, as "How your data is processed". This is optional.

### How to config
The link comes from the `privacyNoticeUrl` key of `.well-known/linagora-ecosystem`, else from `PRIVACY_NOTICE_URL` in [env.file].

- In `.well-known/linagora-ecosystem` (web, Android and iOS):
```json
"privacyNoticeUrl": "https://example.com/privacy"
```
- In [env.file] (web fallback, read only when the ecosystem has no valid value):
```PRIVACY_NOTICE_URL=https://example.com/privacy```
- To show no link: leave both empty or remove both keys.

Rules:
- Only an absolute `http://` or `https://` URL is accepted. Any other value is ignored and logs a warning.
- In `env.file`, link to the page itself: its parser drops a `#fragment` and a `$` inside the value, even in quotes.
- The link opens in a new tab on web and in the browser on Android and iOS.

### Platforms
- Web, Android and iOS read the ecosystem key once the mailbox has loaded, so the link changes per deployment without a rebuild. The Android and iOS apps bundle `env.file` at build time, so store builds show a link only through the ecosystem key.
