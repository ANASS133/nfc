# Open questions

What is listed here is not defined. Do not assume an answer. An answer becomes a new contract version.

| # | Question | Affects |
|---|---|---|
| Q1 | What data and wording go on the printed certificate, and who approves the wording in Arabic and French? | `printRequest` |
| Q4 | Are documents attached to a request? Which ones, and by whom? Files can be uploaded, but no route links a file to a request | `uploadFiles` |
| Q5 | Which details and witnesses does a birth certificate need? | `printRequest`, request creation |
| Q6 | Which SMS provider, and what does the message say? The contract does not depend on the provider | `Message.text` |
| Q8 | Format of a CIN (1 or 2 letters and 1 to 6 digits is assumed), of a residence card number and of a civil registry number | citizens |
| Q9 | May the tablet register a citizen whose address is in another annexe? Only creating the request is refused today | `kioskRegister` |
| Q10 | How long does a tablet stay signed in? 30 days is used | `login` |
| Q11 | `PATCH /api/citizens/{id}` answers 409 `changed`, all other routes `version_conflict`. Align it? That would be a breaking change | `updateCitizen` |
