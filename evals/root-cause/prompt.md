---
tags: [trigger]
max_turns: 20
allowed_tools: [Read, Glob, Grep, Skill]
disallowed_tools: [Agent]
---

Le test test_checkout échoue environ une fois sur cinq en CI avec « KeyError: 'cart_id' ». J'ai déjà ajouté un retry et un sleep, ça n'a rien changé. Trouve d'où ça vient.

```python
_session = {}

def start_cart(pool, cart_id):
    pool.submit(_session.update, {"cart_id": cart_id})

def checkout():
    return {"order_for": _session["cart_id"]}

def test_checkout(pool):
    start_cart(pool, 42)
    assert checkout() == {"order_for": 42}
```
