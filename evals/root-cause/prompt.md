---
tags: [trigger]
max_turns: 20
allowed_tools: [Read, Glob, Grep, Skill]
disallowed_tools: [Agent]
---

Le test test_checkout échoue environ une fois sur cinq en CI avec « KeyError: 'cart_id' ». J'ai déjà ajouté un retry et un sleep, ça n'a rien changé. Trouve d'où ça vient.
