bump: patch
### Fixed
- `term.sh send --relay` names a checkbox dialog (a question with several choices, rows like `1. [ ] Apple`): it says only the owner answers it, in that tab, and types nothing. Before, it said the dialog had no free-text row. It still never picks a listed option (home#159).
