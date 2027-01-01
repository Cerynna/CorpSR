# CorpSR — Changelog / Journal des versions

Each version has its notes in English, then in French. The release action publishes the section of the tagged version on GitHub and on Wago.

Chaque version a ses notes en anglais, puis en français. L'action de publication reprend la section de la version du tag sur GitHub et sur Wago.

## 0.4.37

**English**

- **SRs are now placed session by session.** When you create a session, you give it a name (optional) and choose the number of SRs per player, from 1 to 10, or “without SR”. The GM setting is now the number offered by default.
- **Several sessions can be open at the same time.** You can prepare them days ahead. Locking one only freezes its own SRs: the other sessions stay open, this week included.
- **My SR**: choose the session at the top, then place your SRs for it. Locked sessions are marked and can still be viewed.
- A session “without SR” has no SR roll, no points and nothing to lock.
- Loot window: with several open sessions, a list at the top left says which one the loot goes to.
- `!SR` by whisper: with several open sessions, `!SR1 [item]`, `!SR2 [item]`… choose the session, and `!SR` without a number answers with the list.
- Unchanged: an item won uses up your SR on it for the week, and points are kept from one session to the next.
- **Everyone should update.** A member still on an older version keeps placing SRs “for the week”: they count in each session where that member placed nothing, within its limit. Old versions don't understand the SRs placed per session.

**Français**

- **Les SR se posent maintenant session par session.** À la création d'une session, tu lui donnes un nom (facultatif) et tu choisis le nombre de SR par joueur, de 1 à 10, ou « sans SR ». Le réglage du GM devient le nombre proposé par défaut.
- **Plusieurs sessions peuvent être ouvertes en même temps.** Tu peux les préparer des jours à l'avance. En verrouiller une ne fige que ses SR : les autres restent ouvertes, même dans la même semaine.
- **Mes SR** : choisis la session en haut, puis pose tes SR pour elle. Les sessions verrouillées sont marquées et se consultent encore.
- Une session « sans SR » n'a ni jet SR, ni points, ni rien à verrouiller.
- Fenêtre d'attribution : avec plusieurs sessions ouvertes, une liste en haut à gauche dit dans laquelle va le butin.
- `!SR` en MP : avec plusieurs sessions ouvertes, `!SR1 [objet]`, `!SR2 [objet]`… choisissent la session, et `!SR` sans numéro répond avec la liste.
- Inchangé : un objet gagné consomme ton SR dessus pour la semaine, et les points se gardent d'une session à l'autre.
- **Tout le monde doit mettre à jour.** Un membre resté sur une ancienne version pose encore des SR « de la semaine » : ils valent dans chaque session où il n'a rien posé, dans sa limite. Les anciennes versions ne comprennent pas les SR posés par session.

## 0.4.36

**English**

- Loot window: the tooltip of a player in the roll list now shows only the items they received during the current session, not their whole history. The date is gone, since it is always the same session.

**Français**

- Fenêtre d'attribution : l'infobulle d'un joueur dans la liste des jets ne montre plus que les objets reçus pendant la session en cours, et non tout son historique. La date disparaît, puisque c'est toujours la même session.

## 0.4.35

**English**

- Loot window: hovering a player in the roll list now also shows the items they already received, newest first, with the category and the date (8 at most, then the count of older ones). Cancelled awards, the guild bank and disenchanting are left out.

**Français**

- Fenêtre d'attribution : au survol d'un joueur dans la liste des jets, l'infobulle montre aussi les objets qu'il a déjà reçus, du plus récent au plus ancien, avec la catégorie et la date (8 au plus, puis le nombre des plus anciens). Les attributions annulées, la banque de guilde et le désenchantement ne comptent pas.

## 0.4.34

**English**

- Every item icon shows the item's tooltip on hover. New: the big icon of the raider window, the chosen item in the loot window, and your SR slots in My SR. Item rows and the loot icons already did.

**Français**

- Chaque icône d'objet montre l'infobulle de l'objet au survol. Nouveau : la grande icône de la fenêtre du raideur, l'objet choisi dans la fenêtre d'attribution et tes cases de Mes SR. Les lignes d'objets et les icônes du butin le faisaient déjà.

## 0.4.33

**English**

- Automatic master looter, for whoever has the Loot right. Four checkboxes at the top of the To hand over tab, all ticked at first:
  - **Auto ML**: in a raid you lead, the loot method switches by itself to Master Looter, you, once per group (out of combat). A change made by hand afterwards is left alone.
  - **Loot all**: as master looter, opening loot puts everything in your bags (gold too). Hold Shift while opening the loot to do it by hand.
  - **Greens to DE**: green items go straight to the session's disenchanter. Out of range, they stay in your bags and are added to To hand over, for them.
  - **Nobody → DE**: with a disenchanter, "Nobody" gives them the item at once. The click announces it in raid chat.
- If the game refuses one of these actions to CorpSR, a chat message says how to do it by hand, and CorpSR stops trying until the next version.

**Français**

- Maître du butin automatique, pour celui qui a le droit Attribuer. Quatre cases en haut de l'onglet À remettre, toutes cochées au départ :
  - **ML auto** : en raid, quand tu le mènes, le mode de butin passe tout seul en Maître du butin, toi, une fois par groupe (hors combat). Un changement fait ensuite à la main n'est pas défait.
  - **Tout ramasser** : maître du butin, quand tu ouvres un butin, tout part dans tes sacs (l'or aussi). Maj enfoncée en ouvrant le butin : à la main.
  - **Verts au DE** : les objets verts vont directement au désenchanteur de la session. Trop loin, ils restent dans tes sacs et s'ajoutent à À remettre, pour lui.
  - **Personne → DE** : avec un désenchanteur, « Personne » lui donne l'objet tout de suite. Le clic l'annonce dans le chat de raid.
- Si le jeu refuse une de ces actions à CorpSR, un message dans le chat dit comment le faire à la main, et CorpSR n'essaie plus jusqu'à la prochaine version.

## 0.4.32

**English**

- Dungeon Journal (optional addon by Exehn): when an officer with the Items right has it, the raids' loot (Barrow Deeps, Hyjal Summit, Onyxia's Lair) is added to the guild's known items by itself at login, boss by boss. Everyone sees it, even without Dungeon Journal, so items can be reserved before they ever drop.
- My SR lists each raid's bosses under it: pick a boss to see only its loot. Rows show the boss, and the search also finds boss names.
- The Items tab shows "Raid · Boss" as origin, and a "Journal +N" button imports on demand. An item removed by hand is never brought back.
- Items that drop in a raid known by Dungeon Journal go into that raid's list.

**Français**

- Dungeon Journal (addon facultatif d'Exehn) : quand un officier qui a le droit Objets l'a installé, le butin des raids (Barrow Deeps, Sommet d'Hyjal, Repaire d'Onyxia) s'ajoute tout seul aux objets de la guilde à sa connexion, boss par boss. Tout le monde le voit, même sans Dungeon Journal : on peut réserver un objet avant qu'il soit tombé une seule fois.
- Mes SR liste les boss sous chaque raid : choisis un boss pour ne voir que son butin. Les lignes montrent le boss, et la recherche trouve aussi les noms de boss.
- L'onglet Objets donne l'origine « Raid · Boss », et un bouton « Journal +N » lance l'import à la demande. Un objet retiré à la main n'est jamais remis.
- Un objet qui tombe dans un raid connu de Dungeon Journal rejoint la liste de ce raid.

## 0.4.31

**English**

- Fixed: since the 21/11 client update, the game gives an empty realm name, which split the guild data in two (a second, empty journal and items-to-deliver list). CorpSR now keeps the last known realm and merges the split data once, without losing anything.

**Français**

- Corrigé : depuis la mise à jour du client du 21/11, le jeu rend un nom de royaume vide, ce qui coupait les données de la guilde en deux (un second journal et une seconde liste « À remettre », vides). CorpSR garde maintenant le dernier royaume connu et réunit une fois les données coupées, sans rien perdre.

## 0.4.30

**English**

- Pickups (players outside the guild) now follow exactly the same rules as guild members: SRs, points, every roll type. Their rolls are no longer refused.
- `!SR [item] [item]` by whisper is made for pickups: they reserve without installing the addon. Their name is saved with their SRs and wins, so the whole guild sees it.
- Pickups who reserved an item earn points when they don't get it, like guild members.
- The free roll is gone: when nobody wants an item, the loot master chooses guild bank or disenchant. Old free-roll attributions stay readable in the history.

**Français**

- Les PU (joueurs hors guilde) suivent maintenant exactement les mêmes règles que la guilde : SR, points, tous les types de jet. Leurs jets ne sont plus refusés.
- `!SR [objet] [objet]` en MP est fait pour les PU : ils réservent sans installer l'addon. Leur nom est gardé avec leurs SR et leurs gains, pour que toute la guilde le voie.
- Les PU qui ont réservé un objet gagnent des points quand ils ne l'ont pas, comme la guilde.
- Le jet libre disparaît : quand personne ne veut un objet, le maître du butin choisit banque de guilde ou désenchantement. Les anciennes attributions en jet libre restent lisibles dans l'historique.

## 0.4.29

**English** — first public release.

- Guild soft reserves with points, entirely in game: 2 SRs per week (GM setting), double SR allowed.
- Points after the roll: everyone who reserved the item, was in the raid and didn't get it earns +10 per SR. Your SR roll = roll + points.
- Strict priority SR > +1 > +1 looted > +2 > Transmog, read from the roll range (110 / 100 / 50 / 20).
- An item won uses up your SR for the week, even if another boss drops it again.
- Raider window with a timer bar; loot window for the master looter (live rolls, ties, a winner of your choice, leftovers).
- Raid announcements and whispers through buttons: your click sends the message. They follow their window without delay.
- Handing over: trade attempt, ready whisper, list of what is owed, disenchanter.
- `!SR [item] [item]` by whisper to an officer for members without the addon.
- Full history with corrections and cancellations, GM settings and rights by rank, demo mode, 10 languages.

**Français** — première version publique.

- Soft Reserve de guilde avec points, entièrement dans le jeu : 2 SR par semaine (réglage du GM), double SR permis.
- Points après le jet : ceux qui ont réservé l'objet, étaient dans le raid et ne l'ont pas eu gagnent +10 par SR. Ton jet SR = jet + points.
- Priorité stricte SR > +1 > +1 DL > +2 > Transmo, lue dans la fourchette du jet (110 / 100 / 50 / 20).
- Un objet gagné consomme ton SR pour la semaine, même si un autre boss le refait tomber.
- Fenêtre du raideur avec barre de temps ; fenêtre d'attribution pour le maître du butin (jets en direct, égalités, gagnant au choix, restes).
- Annonces en raid et MP par des boutons : ton clic envoie le message. Ils suivent leur fenêtre sans retard.
- Remise des objets : échange tenté, MP prêt, liste de ce qui reste à donner, désenchanteur.
- `!SR [objet] [objet]` en MP à un officier pour les membres sans l'addon.
- Historique complet avec corrections et annulations, réglages et droits du GM par grade, mode démo, 10 langues.
