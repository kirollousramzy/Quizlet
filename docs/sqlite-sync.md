# SQLite and score synchronization

Scores are saved with the match in a single SQLite transaction. The queue
records the Firebase UID captured when the round starts. The Provider
controller reads only the active registered player's queue and removes an
entry after Firestore acknowledges it. It retries every 15 seconds while
there is a failed upload and the app is open, and tries again on resume
or when another round is saved. Old entries without a UID are kept locally.

- **Retried score upload.** Use the local match ID as the document ID under
  the player's scores. Firestore saves the receipt, adds the points to the
  global total and checks the weekly best in one transaction. If a response
  is lost, the retry finds the receipt and skips the whole update.
- **Nickname chosen offline.** It is saved in `players.queued_nickname` and
  uploaded before the queued scores. If another player took it meanwhile, the
  first claim in Firestore wins and the player gets the last online name back.
- **Challenge or pack shared offline.** Challenges are kept in the
  `challenges` table, so they open without a connection. One sent offline has
  the status `waiting`; a pack shared offline is in `pending_shares`. Both get
  their Firestore ID on the phone, so a retried upload cannot create a copy.
- **Global rank.** Add each registered player's solo and daily scores.
  Guest, sample, pass-and-play and custom pack rounds stay local. Friend
  challenges have their own results. On both boards the rank is one plus
  the number of players with more points, so tied players share a rank.
- **Weekly best score.** Each week starts on Monday at midnight in Cairo.
  Convert the match completion time to Africa/Cairo before finding the
  Monday date, including for scores uploaded later from the offline queue.
  Compare the new score with the player's saved best in the same
  transaction. The highest score wins and equal scores keep the saved result.
- **Repeated challenge attempt.** Each challenge has one attempt document
  per participant. The earliest completion timestamp takes precedence, with
  the lower match ID breaking a timestamp tie. This lets an earlier round
  played offline take precedence when it reaches Firestore later. Challenge
  timestamps come from the recording device.

Firestore rules enforce account ownership, immutable score receipts,
increasing weekly bests, and challenge membership and attempt ordering.
Challenge gameplay can pass the challenge ID and its saved question loader
to the existing question screen. A challenge document must contain
`senderUid` and `recipientUid`. `ChallengesScreen` and `ChallengeDetailsScreen` are the UI for it.

Use `firebase emulators:start --only auth,firestore` with a demo project to
exercise the rules locally. A live database requires a region and deployment
of `firestore.rules` to the team's Firebase project.
