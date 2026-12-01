# Coffre MFA — application Android

Coffre personnel pour vos comptes MFA (Google, Microsoft, Oracle…), hors ligne et chiffré.
Version actuelle : **phase 0** (socle, moteur TOTP, imports, compilation automatique).

## Installer sans rien sur le PC

Tout se fait dans le navigateur. Le PC ne sert qu'à ouvrir GitHub.

1. **Créer le dépôt** : sur github.com (compte gratuit), cliquez sur **New repository**.
   Nom : `coffre-mfa`, visibilité **Private**, puis **Create repository**.
2. **Envoyer les fichiers** : sur la page du dépôt, cliquez sur **uploading an existing file**.
   Glissez tout le contenu du dossier dézippé (y compris le dossier `.github`), puis cliquez sur **Commit changes**.
   Si le dossier `.github` n'est pas envoyé, créez-le à la main : **Add file → Create new file**,
   nom `.github/workflows/build.yml`, puis collez le contenu du fichier.
3. **Attendre la compilation** : onglet **Actions**. Le premier build prend environ 10 minutes.
4. **Installer sur le téléphone** : ouvrez le build terminé. Le résumé affiche un **QR code**.
   Scannez-le avec l'appareil photo du téléphone (soyez connecté à GitHub dans le navigateur du téléphone,
   car le dépôt est privé). Android demande d'autoriser l'installation d'applications inconnues la première fois.

Le lien du QR code pointe toujours vers la **dernière version** :
`https://github.com/VOTRE-NOM/coffre-mfa/releases/latest/download/coffre-mfa.apk`.
Le même QR code reste donc valable pour toutes les versions suivantes.

## Signature stable (plus tard)

Sans clé personnelle, chaque build est signé avec une clé de test différente : pour installer une
nouvelle version, il faut d'abord désinstaller l'ancienne. Ce n'est pas gênant en phase 0 (comptes fictifs).
Avant d'y mettre de vrais comptes, ajoutez une clé personnelle dans
**Settings → Secrets and variables → Actions → New repository secret**, nom `ANDROID_DEBUG_KEYSTORE`.

## Structure

```
lib/
  core/otp/          calcul TOTP / HOTP, Base32
  core/config/       paramètres déclaratifs, profils exportables
  importers/         liens otpauth://, export Google otpauth-migration://
  vault/             modèle de compte, comptes de démonstration
  ui/                thème « nuit violette », écran des codes
test/                vecteurs officiels RFC 6238, imports, paramètres
.github/workflows/   compilation de l'APK, release et QR code
```

Le dossier `android/` est généré automatiquement au premier build.
L'APK de release ne demande pas la permission Internet : rien ne peut sortir du téléphone.
