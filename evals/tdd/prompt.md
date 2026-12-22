---
tags: [trigger]
max_turns: 20
allowed_tools: [Read, Glob, Grep, Skill]
disallowed_tools: [Agent]
---

Ma fonction Python slugify(text) laisse deux tirets à la suite quand le titre contient « & ». Corrige-la en commençant par un test :

```python
def slugify(text):
    return re.sub(r"[^a-z0-9]", "-", text.lower())
```
