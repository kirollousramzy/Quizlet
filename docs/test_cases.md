# Test cases

Generated from the test files. Run them all with `scripts/run_all_tests.sh` (Linux/macOS) or `scripts\run_all_tests.cmd` (Windows); see `scripts/README.md`.

399 test cases are listed (some run once per input, so `flutter test` reports more). Fill in the Result column from the auto-test logs for the scoreboard in the project document.

## Unit: `test/unit/api/trivia_api_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 1 | TriviaApi.fetchCategories | parses categories and skips invalid entries | |
| 2 | TriviaApi.fetchCategories | loads the list once and reuses it | |
| 3 | TriviaApi.fetchCategories | tries again after a failed load | |
| 4 | TriviaApi.fetchQuestions | requests encoded multiple-choice questions with the filters | |
| 5 | TriviaApi.fetchQuestions | leaves out difficulty and category when any is chosen | |
| 6 | TriviaApi.fetchQuestions | uses the category id chosen from the API list | |
| 7 | TriviaApi.fetchQuestions | throws a clear message for API response code 1 | |
| 8 | TriviaApi.fetchQuestions | throws when the API returns no questions | |
| 9 | TriviaApi.fetchQuestions | maps a server error to a TriviaException that allows the cache | |

## Unit: `test/unit/api/trivia_client_interceptors_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 10 | - | creates one client with four interceptors and JSON headers | |
| 11 | Token interceptor | requests a session token and adds it to question requests | |
| 12 | Token interceptor | reuses the token for the next question request | |
| 13 | Token interceptor | does not add a token to category requests | |
| 14 | Token interceptor | recovers from an expired token (response code 3 / 4) | |
| 15 | Token interceptor | gives up after one refresh if the new token also fails | |
| 16 | Error-mapping interceptor | turns API response code 1 into a clear TriviaException | |
| 17 | Error-mapping interceptor | turns a 404 into an app exception | |
| 18 | Retry interceptor | retries a server error and returns the later success | |
| 19 | Retry interceptor | retries API rate-limit code 5 and spaces the requests out | |
| 20 | Retry interceptor | does not retry a client error such as 404 | |
| 21 | Retry interceptor | stops after two retries | |

## Unit: `test/unit/api/trivia_exception_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 22 | TriviaException.forResponseCode (API codes to messages) | code 0 and a missing code are not errors | |
| 23 | TriviaException.forResponseCode (API codes to messages) | code 1: not enough questions | |
| 24 | TriviaException.forResponseCode (API codes to messages) | code 2: invalid parameter | |
| 25 | TriviaException.forResponseCode (API codes to messages) | codes 3 and 4: token problems | |
| 26 | TriviaException.forResponseCode (API codes to messages) | code 5: rate limit | |
| 27 | TriviaException.forResponseCode (API codes to messages) | unknown codes get a general message | |
| 28 | TriviaException.forResponseCode (API codes to messages) | API errors do not fall back to the offline cache | |
| 29 | TriviaException.fromDio (Dio errors to messages) | timeouts say so and allow cached questions | |
| 30 | TriviaException.fromDio (Dio errors to messages) | no connection allows cached questions | |
| 31 | TriviaException.fromDio (Dio errors to messages) | HTTP 429 becomes the rate-limit message | |
| 32 | TriviaException.fromDio (Dio errors to messages) | a server error allows cached questions | |
| 33 | TriviaException.fromDio (Dio errors to messages) | an API code inside an error response is used | |
| 34 | TriviaException.fromDio (Dio errors to messages) | keeps a TriviaException that an interceptor already made | |

## Unit: `test/unit/core/daily_progress_and_week_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 35 | DailyProgress (home screen streak) | dateKey uses the calendar day | |
| 36 | DailyProgress (home screen streak) | a streak played today is kept | |
| 37 | DailyProgress (home screen streak) | a streak last played yesterday is about to end | |
| 38 | DailyProgress (home screen streak) | a streak with a missed day is lost | |
| 39 | DailyProgress (home screen streak) | a new player has no streak | |
| 40 | DailyProgressStore | playing on consecutive days grows the streak | |
| 41 | DailyProgressStore | playing twice on the same day counts once | |
| 42 | DailyProgressStore | missing a day starts the streak again | |
| 43 | DailyProgressStore | each account has its own streak | |
| 44 | Weekly leaderboard week (Cairo time) | a Wednesday belongs to the week starting that Monday | |
| 45 | Weekly leaderboard week (Cairo time) | Monday 00:30 in Cairo is already the new week | |
| 46 | Weekly leaderboard week (Cairo time) | Sunday evening in Cairo is still the old week | |
| 47 | Weekly leaderboard week (Cairo time) | the next week starts within seven days | |

## Unit: `test/unit/core/game_engine_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 48 | Scoring with time bonus and streaks | a wrong answer scores nothing, even with time left | |
| 49 | Scoring with time bonus and streaks | a correct answer scores base points plus seconds left | |
| 50 | Scoring with time bonus and streaks | a faster answer scores more than a slower one | |
| 51 | Scoring with time bonus and streaks | negative seconds never reduce the score | |
| 52 | Scoring with time bonus and streaks | the first correct answer has no streak bonus | |
| 53 | Scoring with time bonus and streaks | each extra answer in a row adds the streak step | |
| 54 | Scoring with time bonus and streaks | the streak bonus is capped | |
| 55 | StreakTracker | counts correct answers in a row and resets on a miss | |
| 56 | StreakTracker | keeps a separate streak for each pass-and-play player | |
| 57 | 50/50 lifeline | always removes exactly two wrong answers | |
| 58 | 50/50 lifeline | leaves the correct answer and one wrong answer | |
| 59 | 50/50 lifeline | does not change the question | |
| 60 | Game states (setup -> playing -> finished) | a new round starts in setup | |
| 61 | Game states (setup -> playing -> finished) | moves from setup to playing to finished | |
| 62 | Game states (setup -> playing -> finished) | cannot finish a round that has not started | |
| 63 | Game states (setup -> playing -> finished) | cannot start a round twice | |
| 64 | Game states (setup -> playing -> finished) | cannot restart or finish again after finishing | |
| 65 | Challenge result comparison | waits until both players have a score | |
| 66 | Challenge result comparison | a higher score wins | |
| 67 | Challenge result comparison | equal scores are a tie, including zero | |
| 68 | Challenge result comparison | labels match the challenge screen text | |

## Unit: `test/unit/core/quiz_database_lifecycle_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 69 | - | schedules closing when the app goes to the background | |
| 70 | - | coming back before the delay keeps the database open | |
| 71 | - | closes after the delay in the background | |

## Unit: `test/unit/models/trivia_question_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 72 | TriviaQuestion.fromJson (API response decoding) | decodes url3986-encoded question, answers and category | |
| 73 | TriviaQuestion.fromJson (API response decoding) | keeps the correct answer and all three wrong answers | |
| 74 | TriviaQuestion.fromJson (API response decoding) | answers cannot be changed after decoding | |
| 75 | TriviaQuestion.fromJson (API response decoding) | decodes special characters such as & and accents | |
| 76 | TriviaQuestion.fromJson (API response decoding) | fails on a malformed response | |
| 77 | TriviaQuestion shared JSON (custom packs and challenges) | round-trips through toSharedJson and fromSharedJson | |
| 78 | TriviaQuestion shared JSON (custom packs and challenges) | accepts a valid question | |
| 79 | TriviaQuestion shared JSON (custom packs and challenges) | rejects <each invalid case> | |
| 80 | TriviaQuestion shared JSON (custom packs and challenges) | rejects something that is not a map | |

## Unit: `test/unit/repositories/challenge_store_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 81 | isFriendCode | accepts a Firebase user id | |
| 82 | isFriendCode | rejects short codes and symbols | |
| 83 | send | saves the exact question set for the friend | |
| 84 | send | rejects challenging yourself | |
| 85 | send | rejects a friend code nobody has enabled | |
| 86 | send | rejects a round with fewer questions than chosen | |
| 87 | - | loadInbox lists sent and received challenges, newest first | |
| 88 | loadQuestions | returns the stored questions | |
| 89 | loadQuestions | rejects a challenge with too few questions | |
| 90 | - | loadScores reads each player’s attempt | |

## Unit: `test/unit/repositories/firestore_score_store_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 91 | solo scores | adds the points to the global and weekly leaderboards | |
| 92 | solo scores | adds up the global total of several matches | |
| 93 | solo scores | a retried upload of the same match does not count twice | |
| 94 | solo scores | keeps the best weekly score, not the latest | |
| 95 | challenge attempts | saves the attempt without touching the leaderboards | |
| 96 | challenge attempts | only the first completed attempt counts | |
| 97 | challenge attempts | an earlier attempt uploaded late replaces a later one | |
| 98 | challenge attempts | rejects a player who is not part of the challenge | |
| 99 | challenge attempts | rejects a challenge that does not exist | |
| 100 | - | stores the completion time as a timestamp | |

## Unit: `test/unit/repositories/leaderboard_repository_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 101 | - | ranks the global leaderboard from the highest score | |
| 102 | - | players with the same score share a rank | |
| 103 | - | shows "Player" when someone has no nickname | |
| 104 | - | adds your own rank when you are outside the top ten | |
| 105 | - | reads only this week for the weekly ranking | |

## Unit: `test/unit/repositories/player_repository_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 106 | open | uses the nickname saved on the phone | |
| 107 | open | saves a new player without a nickname | |
| 108 | reserveNickname | claims a free nickname | |
| 109 | reserveNickname | refuses a nickname another player has, ignoring case | |
| 110 | reserveNickname | releases the old nickname when renaming | |
| 111 | reserveNickname | allows changing only the capitals of your own name | |
| 112 | - | watchProfile follows nickname changes and saves them | |

## Unit: `test/unit/repositories/shared_question_pack_store_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 113 | - | a published pack can be fetched with its code | |
| 114 | - | saves the owner with the shared pack | |
| 115 | - | rejects a code with the wrong format | |
| 116 | - | explains when no pack has the code | |
| 117 | - | rejects a shared pack with an invalid question | |

## Unit: `test/unit/repositories/trivia_repository_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 118 | loadRound | returns online questions and caches them for offline play | |
| 119 | loadRound | still returns online questions if caching fails | |
| 120 | loadRound | plays cached questions when the API cannot be reached | |
| 121 | loadRound | explains when there are not enough cached questions | |
| 122 | loadRound | shows API errors that the cache cannot fix | |
| 123 | loadCategories | returns API categories and saves them | |
| 124 | loadCategories | uses saved categories when offline | |
| 125 | loadCategories | fails when offline with nothing saved | |
| 126 | - | markShown records the question in the cache | |

## Unit: `test/unit/validation/validation_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 127 | Nickname validation (3–15 characters) | accepts names of 3 and 15 characters | |
| 128 | Nickname validation (3–15 characters) | rejects names that are too short or too long | |
| 129 | Nickname validation (3–15 characters) | ignores spaces around the name | |
| 130 | Nickname validation (3–15 characters) | counts characters, not bytes | |
| 131 | Nickname validation (3–15 characters) | rejects slashes and control characters | |
| 132 | Email validation | accepts a normal address | |
| 133 | Email validation | rejects empty and malformed addresses | |
| 134 | Question pack validation (5–50 questions, title) | rejects an empty title | |
| 135 | Question pack validation (5–50 questions, title) | rejects fewer than 5 questions | |
| 136 | Question pack validation (5–50 questions, title) | rejects more than 50 questions | |

## Unit: `test/unit/view_models/app_settings_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 137 | - | uses the system theme and all notifications on first launch | |
| 138 | - | saves the theme and restores it on the next launch | |
| 139 | - | saves notification choices | |

## Unit: `test/unit/view_models/challenge_details_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 140 | pending | is false when no attempt is waiting to sync | |
| 141 | pending | is true when this challenge’s score is queued | |
| 142 | pending | ignores queued scores of other rounds | |
| 143 | pending | is checked again when the player comes back from the round | |
| 144 | scoresFor | finds your score and your friend’s as the sender | |
| 145 | scoresFor | works the same for the recipient | |
| 146 | - | outcome compares both scores | |
| 147 | - | loads the challenge, its scores and its questions | |

## Unit: `test/unit/view_models/challenges_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 148 | tabs | shows the received challenges first | |
| 149 | tabs | switches to the sent challenges | |
| 150 | validateFriendCode | rejects your own code | |
| 151 | validateFriendCode | rejects a code with the wrong format | |
| 152 | validateFriendCode | accepts a friend’s code | |
| 153 | - | enableFriendCode lets friends find you | |
| 154 | send | sends the loaded round and switches to the sent tab | |
| 155 | send | explains when the friend code is unknown | |
| 156 | send | shows the API message when questions cannot load | |

## Unit: `test/unit/view_models/daily_challenge_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 157 | categoryFor | is the same all day | |
| 158 | categoryFor | changes from one day to the next | |
| 159 | categoryFor | is one of the basic categories | |
| 160 | - | the round has 10 questions in today’s category | |
| 161 | - | knows whether today was played | |
| 162 | - | refresh loads the progress again and updates the screen | |

## Unit: `test/unit/view_models/game_setup_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 163 | loadCategories | shows the categories from the API | |
| 164 | loadCategories | marks categories that came from the offline cache | |
| 165 | loadCategories | keeps the basic categories when loading fails | |
| 166 | loadCategories | resets a chosen category that no longer exists | |
| 167 | validateName | requires a name | |
| 168 | validateName | rejects the same name twice, ignoring case and spaces | |
| 169 | validateName | ignores the hidden fields of players not playing | |
| 170 | buildSettings | a solo round has no player names | |
| 171 | buildSettings | pass-and-play keeps the trimmed names of the chosen players | |
| 172 | buildSettings | uses the chosen category id and name | |
| 173 | - | offers 5 to 50 questions and 2 to 4 players | |
| 174 | - | notifies the screen when a choice changes | |
| 175 | - | starts in pass-and-play when asked | |

## Unit: `test/unit/view_models/home_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 176 | daily streak | loads the signed-in player’s streak | |
| 177 | daily streak | is empty when nobody is signed in | |
| 178 | daily streak | reloads when the app comes back | |
| 179 | canChallenge | is false without a player | |
| 180 | canChallenge | is false for a guest | |
| 181 | canChallenge | is true for a signed-in account | |
| 182 | parseNotificationPayload | opens the daily challenge | |
| 183 | parseNotificationPayload | opens a friend challenge | |
| 184 | parseNotificationPayload | ignores a notification for another player | |
| 185 | parseNotificationPayload | ignores a friend challenge for a guest | |
| 186 | parseNotificationPayload | ignores a malformed payload or no player | |
| 187 | - | takeNotificationTarget reads and clears the tapped one | |
| 188 | signOut | signs out and clears the notifications | |
| 189 | signOut | reports a failed sign-out | |
| 190 | notification checks | check right away when notifications are supported | |
| 191 | notification checks | do nothing where notifications are not supported | |

## Unit: `test/unit/view_models/leaderboard_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 192 | - | loads the global ranking when created | |
| 193 | - | switches to the weekly ranking | |
| 194 | - | reports a failed load | |
| 195 | - | notifies listeners while loading and when done | |
| 196 | - | reloads after queued scores finish uploading | |
| 197 | - | does nothing for a guest without an account | |
| 198 | - | stops listening to uploads when disposed | |

## Unit: `test/unit/view_models/login_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 199 | - | starts on the sign-in form | |
| 200 | - | switching forms clears the last message | |
| 201 | validatePassword | requires a password | |
| 202 | validatePassword | accepts any password to sign in | |
| 203 | validatePassword | needs 8 characters to register | |
| 204 | - | signs in with the trimmed email | |
| 205 | - | is loading while the request runs | |
| 206 | - | registers a new account | |
| 207 | reset password | sends the link and returns to sign in | |
| 208 | reset password | does not reveal that no account uses the email | |
| 209 | reset password | shows other errors | |
| 210 | - | continues as a guest | |
| 211 | - | clearFeedback hides the message once the player types | |
| 212 | messageFor | wrong credentials share one message | |
| 213 | messageFor | explains common problems | |
| 214 | messageFor | has a general message for unknown codes | |

## Unit: `test/unit/view_models/match_history_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 215 | - | loads the player’s saved matches | |
| 216 | - | refresh loads the list again | |
| 217 | labels | a sample round is named as such | |
| 218 | labels | shows solo or the number of players | |
| 219 | open | loads the full match and marks it while opening | |
| 220 | open | ignores a second tap while a match is opening | |
| 221 | open | can open another match after a failure | |

## Unit: `test/unit/view_models/profile_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 222 | setPlayer | opens a guest without listening to the cloud profile | |
| 223 | setPlayer | loads the saved nickname of a registered player | |
| 224 | setPlayer | follows nickname changes from the cloud | |
| 225 | setPlayer | keeps the account if the saved profile cannot load | |
| 226 | setPlayer | clears the player on sign-out | |
| 227 | saveNickname | asks a guest to sign in | |
| 228 | saveNickname | rejects an invalid nickname before contacting the cloud | |
| 229 | saveNickname | reports a nickname that is already taken | |
| 230 | saveNickname | saves a free nickname | |
| 231 | saveNickname | reports a failed save | |

## Unit: `test/unit/view_models/question_pack_editor_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 232 | - | a new pack starts empty | |
| 233 | - | editing a pack starts with a copy of its questions | |
| 234 | - | adds, replaces and removes questions | |
| 235 | - | stops at 50 questions | |
| 236 | - | validateTitle requires a title | |
| 237 | save | needs at least 5 questions | |
| 238 | save | saves a new pack | |
| 239 | save | updates an existing pack | |
| 240 | save | shows the store’s validation message | |
| 241 | save | shows a general message when saving fails | |

## Unit: `test/unit/view_models/question_packs_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 242 | - | lists the player’s packs | |
| 243 | - | refresh loads the list again and notifies the screen | |
| 244 | loadPack | returns the saved pack | |
| 245 | loadPack | explains a pack that no longer exists | |
| 246 | run | is busy while the action runs | |
| 247 | run | returns the message of a validation error | |
| 248 | run | returns the message of an ArgumentError | |
| 249 | run | returns the general message for other errors | |
| 250 | run | does not start a second action while one runs | |
| 251 | sharing | publishes the pack and returns its code | |
| 252 | sharing | guests cannot share or import | |
| 253 | sharing | importing saves a copy and refreshes the list | |

## Unit: `test/unit/view_models/question_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 254 | loading | starts at the first question with the full time | |
| 255 | loading | loads an online round from the repository | |
| 256 | loading | marks offline questions as shown so they do not repeat | |
| 257 | loading | shows the API error message | |
| 258 | loading | explains a challenge that cannot load | |
| 259 | loading | plays the sample round after an error | |
| 260 | answering | a correct answer scores base points plus the time left | |
| 261 | answering | a wrong answer scores nothing | |
| 262 | answering | a question can only be answered once | |
| 263 | answering | correct answers in a row build a streak | |
| 264 | answering | tells the screen when a question starts and ends | |
| 265 | lifelines | 50/50 hides two wrong answers and can be used once | |
| 266 | lifelines | skip ends the question without points, once per round | |
| 267 | pass-and-play | players take turns and keep their own scores | |
| 268 | pass-and-play | each player has their own lifelines | |
| 269 | finishing | next returns nothing until the last question | |
| 270 | finishing | returns the result with every answer after the last one | |
| 271 | finishing | a sample round is saved as mixed trivia | |
| 272 | countdown | counts down every second | |
| 273 | countdown | ends the question when the time runs out | |
| 274 | countdown | stops counting once answered | |
| 275 | - | answering before the questions load does nothing | |

## Unit: `test/unit/view_models/results_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 276 | - | works out the summary of the round | |
| 277 | - | does not save a round without an owner | |
| 278 | - | saves the match, starts the score sync and reports it | |
| 279 | - | keeps the challenge id with a challenge round | |
| 280 | - | a question pack round is not synced to the leaderboard | |
| 281 | - | does not sync for a different signed-in player | |
| 282 | - | records the daily challenge streak | |
| 283 | - | a sample round does not count for the daily streak | |
| 284 | - | a failed save can be retried | |

## Unit: `test/unit/view_models/session_view_model_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 285 | - | sets up the profile and score sync for a signed-in player | |
| 286 | - | a guest has a profile but no scores to sync | |
| 287 | - | signing out clears the profile | |
| 288 | - | reports saved data that cannot be opened | |
| 289 | - | stops updating after it is closed | |
| 290 | - | explains each start-up problem | |

## Unit: `test/unit/voice/voice_commands_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 291 | parseVoiceAnswer | <each spoken answer> selects the right option | |
| 292 | parseVoiceAnswer | returns null for words that are not an answer | |
| 293 | parseVoiceAnswer | prefers the exact answer text over a letter | |
| 294 | parseVoiceAnswer | prefers the longest answer that was said | |
| 295 | parseVoiceAnswer | ignores letters beyond the number of options | |
| 296 | questionScript (read aloud) | reads the question and all four options with letters | |
| 297 | questionScript (read aloud) | skips options removed by 50/50 | |
| 298 | matchVoiceCommand | finds a command inside a sentence | |
| 299 | matchVoiceCommand | checks longer phrases first | |
| 300 | matchVoiceCommand | matches whole words only | |
| 301 | matchVoiceCommand | ignores case and punctuation | |
| 302 | matchVoiceCommand | returns null when nothing matches | |
| 303 | - | resultScript reads the final score and accuracy | |

## Widget: `test/widget/accuracy_chart_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 304 | AccuracyStats | adds up the overall accuracy | |
| 305 | AccuracyStats | an empty history has no accuracy | |
| 306 | AccuracyStats | a point gives its ratio and percent | |
| 307 | Accuracy charts on the profile | loads the player's statistics | |
| 308 | Accuracy charts on the profile | shows overall accuracy and a bar per category | |
| 309 | Accuracy charts on the profile | describes the charts for screen readers | |
| 310 | Accuracy charts on the profile | puts the two charts side by side on a tablet | |
| 311 | Accuracy charts on the profile | invites a new player to play first | |
| 312 | Accuracy charts on the profile | offers a retry when loading fails | |

## Widget: `test/widget/challenges_screen_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 313 | - | says when no challenges were received | |
| 314 | - | lists received challenges and switches to sent ones | |
| 315 | - | checks the friend code before continuing | |

## Widget: `test/widget/game_setup_screen_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 316 | - | loads categories from the API repository | |
| 317 | - | offers a retry when categories cannot load | |
| 318 | - | starts a solo round with the default 10 questions | |
| 319 | - | offers 5 to 50 questions | |
| 320 | Pass-and-play names | shows two name fields by default | |
| 321 | Pass-and-play names | requires every name | |
| 322 | Pass-and-play names | rejects the same name twice, ignoring case and spaces | |
| 323 | Pass-and-play names | starts with unique, trimmed names | |
| 324 | Pass-and-play names | keeps typed names when the screen rotates | |

## Widget: `test/widget/home_screen_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 325 | - | shows the daily challenge, streak and game modes | |
| 326 | - | asks a new account to choose a nickname | |
| 327 | - | does not ask a guest for a nickname | |
| 328 | - | a guest is asked to sign in before challenging a friend | |
| 329 | - | explains a failed sign-out | |
| 330 | - | puts the mode cards in two columns on a tablet | |

## Widget: `test/widget/leaderboard_card_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 331 | - | shows the global ranking with your row marked | |
| 332 | - | switches to the weekly ranking | |
| 333 | - | explains a failed load | |
| 334 | - | shows an empty weekly board | |
| 335 | - | asks a guest to sign in | |

## Widget: `test/widget/login_form_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 336 | - | shows the sign-in form | |
| 337 | - | requires an email and a password | |
| 338 | - | rejects an invalid email | |
| 339 | - | signs in with the trimmed email | |
| 340 | - | shows a clear message for wrong credentials | |
| 341 | registration | asks to confirm a password of at least 8 characters | |
| 342 | registration | creates the account when the form is valid | |
| 343 | - | sends a reset link and returns to sign in | |
| 344 | - | continues as a guest | |

## Widget: `test/widget/question_packs_screen_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 345 | - | says when there are no packs yet | |
| 346 | - | lists each pack with play, edit and share | |
| 347 | - | offers a retry when the packs cannot load | |
| 348 | - | shows the share code of a published pack | |
| 349 | - | a guest is asked to sign in to share | |
| 350 | - | checks the pack code before importing | |

## Widget: `test/widget/question_screen_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 351 | Question screen | shows the question, four options, timer, score and lifelines | |
| 352 | Question screen | a correct answer scores base points plus time left | |
| 353 | Question screen | a wrong answer scores nothing and shows the right one | |
| 354 | Question screen | the countdown runs and ends the question at zero | |
| 355 | Question screen | answers in a row build a streak bonus | |
| 356 | Question screen | 50/50 removes two wrong answers and can be used once | |
| 357 | Question screen | skip moves on without points | |
| 358 | Question screen | pass-and-play gives each player a turn | |
| 359 | Responsive answer layout | phone portrait: answers in one column | |
| 360 | Responsive answer layout | tablet: answers in a 2×2 grid | |
| 361 | Responsive answer layout | phone landscape: answers in a 2×2 grid | |
| 362 | Responsive answer layout | rotating keeps the question, lifelines and timer | |

## Widget: `test/widget/results_screen_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 363 | - | shows the final score, accuracy and time taken | |
| 364 | - | reviews each answer with the correct one | |
| 365 | - | lists every player for pass-and-play | |
| 366 | - | puts the score beside the review on a tablet | |

## Widget: `test/widget/voice_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 367 | - | answers by saying the letter | |
| 368 | - | answers by saying the answer text | |
| 369 | - | voice commands use lifelines and move on | |
| 370 | - | reads the question and options aloud | |
| 371 | - | explains when nothing was heard | |
| 372 | - | explains when the microphone is unavailable | |
| 373 | - | the speaker button switches reading on and off | |
| 374 | - | the question screen shows the voice button | |

## Integration: `integration_test/question_pack_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 375 | - | question pack: create a pack, play it, then the round is saved in history but not queued for the leaderboard | |

## Integration: `integration_test/solo_game_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 376 | - | solo game: answer all questions, then the result is saved in history and queued for the leaderboard | |
| 377 | - | pass-and-play game: saved in history but not queued for the leaderboard | |

## Unit: `test/unit/view_models/score_sync_controller_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 378 | - | uploads the queued scores and empties the queue | |
| 379 | - | keeps a score that failed and uploads it on the retry | |
| 380 | - | a failed nickname upload does not block the scores | |

## Unit: `test/unit/repositories/player_repository_test.dart` (nickname chosen offline)

| # | Group | Test case | Result |
|---|---|---|---|
| 381 | - | is queued when there is no connection | |
| 382 | - | is uploaded and leaves the queue | |
| 383 | - | is dropped if another player took it meanwhile | |

## Unit: other view-model additions

| # | Group | Test case | Result |
|---|---|---|---|
| 384 | - | a queued nickname that was taken reloads the online one | |
| 385 | - | pass-and-play gives every player the same number of turns | |

## Widget: `test/widget/player_screens_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 386 | - | Profile shows the player, streak and voice button | |
| 387 | - | Settings shows the saved theme and the notifications | |
| 388 | - | Daily challenge last played (yesterday / today) | |
| 389 | - | Match history lists the saved rounds | |
| 390 | - | Challenge details compare both scores | |

## Integration: `integration_test/offline_data_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 391 | - | offline questions repeat only after the whole category | |
| 392 | - | a nickname chosen offline stays queued on the phone | |

## Unit: `test/unit/repositories/challenge_repository_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 393 | - | a challenge sent offline is uploaded later with the same id | |
| 394 | - | an unknown friend code stops the upload | |
| 395 | - | questions are read from the phone | |

## Unit: offline sharing and notification permission

| # | Group | Test case | Result |
|---|---|---|---|
| 396 | - | a pack shared offline is queued with its code | |
| 397 | - | asks for the permission when notifications are supported | |

## Integration: `integration_test/login_test.dart`

| # | Group | Test case | Result |
|---|---|---|---|
| 398 | - | login: a wrong password is explained, then sign-in works | |

## Integration: `integration_test/solo_game_test.dart` (friend challenge)

| # | Group | Test case | Result |
|---|---|---|---|
| 399 | - | friend challenge: play it, upload the queued score, then see who won | |
