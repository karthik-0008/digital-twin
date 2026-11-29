# ADR-0005: Saving avatars

Status: accepted (Sprint 5)

Storage: an avatar is stored as a small JSON document of numbers and option names (schema_version 2)
in the avatars table, plus a name. No 3D models or images are stored.

The server checks every saved avatar against the same ranges and allowed names the studio uses and
rejects anything else, so bad or oversized data cannot be stored. Unknown fields are refused.

Limits: up to 10 avatars per person. Exactly one is "active" (the one the studio opens by default);
the database enforces this with a partial unique index.

History: when an avatar's numbers change, the previous version is kept in avatar_versions (the
newest 20 per avatar). Name-only changes and saves with identical numbers add nothing. There is no
screen for history yet; the data is kept so one can be added.

Privacy: all queries filter by the signed-in person's id. Another person's avatar answers "not
found", not "forbidden", so its existence is not revealed. Saving needs the data-processing consent;
reading and deleting do not. Account deletion removes avatars and their history. Row-level security
is on with no policies, as for the other tables.

Unsaved work: the studio warns before the tab is closed with unsaved changes. It cannot stop in-app
navigation yet.