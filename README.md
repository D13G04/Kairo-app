# Kairo

Une app de concentration qui mesure le temps réellement travaillé, interruptions comprises.

**[Voir Kairo sur l'App Store](https://apps.apple.com/ch/app/kairo-pomodoro-focus/id6756648791)** · iPhone et iPad, iOS 18 ou plus récent · français et anglais

<p>
  <img src="captures/minuteur.png" width="230" alt="Minuteur de 45 minutes prêt à démarrer">
  <img src="captures/sessions.png" width="230" alt="Liste des sessions de la journée, séparées par les pauses">
  <img src="captures/statistiques.png" width="230" alt="Statistiques de la semaine : temps total, cycles, moyenne par jour et interruptions">
</p>

## Pourquoi

Beaucoup d'apps de productivité donnent l'impression d'avancer. On surestime son travail, on oublie les interruptions, et on confond le temps passé à la bibliothèque avec le temps de travail.

Kairo enregistre ce qui s'est vraiment passé. Une session mise en pause compte comme interrompue, et les statistiques le montrent. Il n'y a ni points ni séries à maintenir : c'est un outil, pas un jeu.

## Ce que fait l'app

- **Minuteur** avec sessions, pauses et cycles réglables
- **Catégories** pour répartir son temps par matière ou par projet
- **Statistiques** par jour, semaine et mois, comparées à la période précédente
- **Blocage d'apps et de sites** pendant les sessions de travail
- **Widget et activité en direct** sur l'écran verrouillé
- **Synchronisation** du minuteur entre appareils par iCloud
- **Sons d'ambiance** pour se concentrer

L'app est gratuite, avec une version Pro. Une version macOS native existe dans le code, mais elle n'est pas publiée sur l'App Store.

## Comment c'est fait

Environ 14 800 lignes de Swift, sans bibliothèque externe.

| Besoin | Technologie |
|---|---|
| Interface iOS et macOS | SwiftUI, AppKit pour les fenêtres sur Mac |
| Données | SwiftData, synchronisé avec iCloud |
| Minuteur partagé entre appareils | CloudKit et notifications silencieuses |
| Blocage d'apps | FamilyControls et ManagedSettings |
| Widget et activité en direct | WidgetKit, ActivityKit, App Intents |
| Graphiques | Swift Charts |
| Achats | StoreKit |

Quelques choix de conception :

- **Le temps est calculé à partir de dates, pas en comptant les secondes.** Le minuteur reste juste même si iOS met l'app en veille.
- **Les statistiques sont calculées dans un `actor` séparé**, pour ne pas bloquer l'interface.
- **Si la base de données ne s'ouvre pas**, l'app démarre quand même, prévient que rien ne sera enregistré et propose de contacter le support.
- **iOS et macOS partagent le même cœur** : données, minuteur et statistiques. Seule l'interface change.

## Extraits de code

L'app étant en ligne, son code complet reste privé. Voici quatre fichiers tirés du projet, sans leurs dépendances : ils se lisent, mais ne se compilent pas seuls.

| Fichier | Ce qu'il montre |
|---|---|
| [TimerEngine.swift](extraits/TimerEngine.swift) | Le cœur du minuteur : départ, pause, reprise et restauration |
| [SessionManager.swift](extraits/SessionManager.swift) | L'enregistrement des sessions, les interruptions et la reprise après un redémarrage |
| [StatsComputationService.swift](extraits/StatsComputationService.swift) | Le calcul des statistiques par jour, semaine et mois |
| [LiveActivityController.swift](extraits/LiveActivityController.swift) | L'activité en direct sur l'écran verrouillé |

Les en-têtes et le code désactivé ont été retirés. Le reste est inchangé.

## Rôle de l'IA

J'ai écrit l'essentiel du code moi-même. J'ai utilisé l'IA en appui, pour des questions, du débogage et certaines parties, sans agent de code.

## État du projet

Projet personnel mené de juin 2025 à mars 2026. L'app reste disponible, mais je n'y ajoute plus de fonctions.

Avec le recul, j'ajouterais des tests automatisés, surtout pour le minuteur et les statistiques. Le projet n'en a pas.

## Crédits

Sons d'ambiance : [LaSonothèque](https://lasonotheque.org).

## Droits

Code et images : tous droits réservés. Les extraits sont publiés pour être lus, pas réutilisés.
