# ADR-0004: Code-generated (procedural) avatar for the MVP

Status: accepted (Sprint 4). Decided by the product owner: option A now, option B later.

Decision: the avatar is built in code from simple deformable shapes. The head is one mesh with a
fixed number of vertices that is moved in place when a slider changes (nothing is rebuilt).
Eyes, brows, nose, lips, ears, hair and facial hair are small shapes placed from the same numbers.

Why: it runs on modest laptops and phones, needs no 3D modelling tools or paid assets, has no
licence risk, and every control from the spec maps directly to a number.

Cost: a stylised, semi-realistic look rather than a realistic human. Features sit on a simplified
head surface, so extreme slider combinations can look odd.

Avatar data: stored as plain numbers and option names (schema_version 2). A better model
can replace the drawing code later without touching saved data.

Switch to a licensed or commissioned model (option B) when there is budget and a team. Triggers:
user feedback on realism, or the start of realistic clothing try-on (Sprint 8).