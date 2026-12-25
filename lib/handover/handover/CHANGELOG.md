# Contract changelog

The version is `info.version` in `openapi.yaml`. A **BREAKING** change raises the major version, a compatible one the minor or patch version. Every entry says what the frontend has to do.

New operations, fields, enum values and error codes are compatible: clients ignore what they do not know.

## 1.2.0 (2026-12-24)

Only planned operations and fields change: nothing live behaves differently.

- **Compatible** Certificate types and refusal reasons are now defined: list, add (`id` and `name` or `label`), edit and deactivate, with `includeInactive` for the admin. Frontend: build these screens against the mock.
- **Compatible** `idType` and `idNumber` are confirmed. With `idType` `none`, `idNumber` is the civil registry number. Frontend: label the field according to `idType`.
- **Compatible** The three audit read routes are confirmed. Frontend: nothing new.

## 1.1.0 (2026-12-24)

- **Compatible** New role `governor`: a placeholder that can only sign in, read `me`, change its password and sign out. It has no annexe and no other role, and only an admin creates it. Frontend: offer it in the admin's account form without an annexe field and alone; after sign-in, show a governor an empty home with password change and sign out.
- **Compatible** New codes: `governor_conversion` (409) on `updateUser`, `fields.roles: governor_alone` and `fields.officeId: not_allowed`. Frontend: translate them.

## 1.0.0 (2026-12-24)

First full contract: every route of the finished application, 61 operations, 20 of them live. The earlier file was a draft, version 0.1.0.

Changes a client built on the draft would notice:

- **BREAKING** `PATCH /api/users/{id}` needs `version`, also to disable or enable. Frontend: send the `version` last read; on 409 `version_conflict`, read again.
- **BREAKING** A temporary password blocks every route except `me`, `logout` and the password change. Frontend: when `mustChangePassword` is true, show the password screen.
- **BREAKING** `x-planned` is replaced by `x-status` and `x-step`, and `x-roles: any` by the list of roles. Frontend: update any script that reads them.
- **BREAKING** `cin` is no longer required in a citizen or in the citizen of a request, because people without a CIN are coming. It is still always sent today. Frontend: treat it as optional.
- **Compatible** Added: account management, annexe routes, and the planned routes for staff, territory, request search, SMS, reasons and audit. Frontend: build from this file; mock what is planned.
