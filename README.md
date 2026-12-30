# ZEC Hub — Vault de scripts privé

Site type LuaProtect, uniquement section **Scripts** : tu crées un script
(nom + code Lua), tu l'enregistres, et tu peux relire sa source plus tard.
Pas de loader, pas d'exécution, et **aucune suppression possible**
(pas de bouton, pas d'endpoint DELETE côté serveur).

## Sécurité (2 étapes)

1. **Mot de passe** : défini côté serveur dans le secret Vercel `APP_PASSWORD`.
2. **Code à usage unique** : après le mot de passe, le serveur envoie un code
   à 6 chiffres sur ton **webhook Discord** (`DISCORD_WEBHOOK_URL`).
   Le code est dérivé du mot de passe + fenêtre de 5 minutes (HMAC) :
   aucun code n'est stocké, il est recalculé à la vérification.

## Déploiement Vercel

1. Importe ce repo dans Vercel.
2. Dans *Settings → Environment Variables*, ajoute :
   - `APP_PASSWORD` = ton mot de passe (secret)
   - `DISCORD_WEBHOOK_URL` = l'URL de ton webhook Discord (secret)
3. Pour un stockage **permanent** sur Vercel, ajoute aussi :
   - `GITHUB_TOKEN` = token fine-grained avec accès **Contents: Read & Write**
     sur le repo de stockage (idéalement un repo **privé dédié**, pour que
     tes sources ne soient jamais publiques)
   - `GITHUB_REPO` = `owner/nom-du-repo-de-stockage`
   - `GITHUB_BRANCH` = `main` (optionnel)
   - `SCRIPTS_PATH` = `zec-scripts.json` (optionnel)
4. Deploy. Sans les variables GitHub, les scripts sont stockés dans un
   fichier local (OK en local, éphémère sur Vercel).

## En local

```bash
APP_PASSWORD=tonpassword DISCORD_WEBHOOK_URL=https://discord.com/api/webhooks/... node dev-server.js
# ou, juste pour tester sans webhook (à NE PAS utiliser en prod) :
APP_PASSWORD=tonpassword DEV_SHOW_CODE=1 node dev-server.js
```

Puis ouvre http://localhost:8080.

## Notes

- Les scripts sont sauvegardés tels quels (nom + source), rien n'est exécuté.
- Il n'existe volontairement **aucun moyen de supprimer** un script
  depuis le site ou l'API.
