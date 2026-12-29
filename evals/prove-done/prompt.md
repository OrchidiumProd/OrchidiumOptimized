---
tags: [trigger]
max_turns: 20
allowed_tools: [Read, Glob, Grep, Skill]
disallowed_tools: [Agent]
---

J'ai fini la fonction total() dans cart.py et je crois que tout marche. Avant que je l'annonce comme terminé à l'équipe, vérifie que c'est vraiment le cas.

```python
# cart.py : la demande était « total du panier, remise en % comprise, arrondi au centime »
def total(items, discount=0):
    return sum(i["price"] * i["qty"] for i in items) * (1 - discount)
```
