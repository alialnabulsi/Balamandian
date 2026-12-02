# Campus Friends, places and meetups

Campus recents live in the existing Map search. The device stores stable place IDs, named starts and the choice of a GPS start in secure account-scoped storage. A recent GPS route requests a fresh fix. Paths selected by a press on the map stay out of route history.

Campus Friends uses the existing member identity, avatar and direct-message services. The map groups people at the same campus area or whose markers would overlap. The badge counts the group and the sheet lists each person. The Map tab sends a place ID from a nearby mapped approach when it has a fresh, sufficiently accurate foreground GPS fix. An out-of-range fix, simulation or loss of Map visibility clears the candidate. The API receives only the current place ID.

## Demonstration

1. Sign in with two authorized fictional accounts in an isolated environment and make them mutual followers. Use an Android device at a mapped approach or an emulator configured with a GPS fix at a supported campus approach. Main Gate has a source-supported preview to the Issam Fares Library Learning Center.
2. In the first account, open Map → Campus Friends → Location sharing. Choose the audience and duration and tap **Start sharing**. Approve foreground location when Android asks. The GPS fix must be fresh and close to a mapped approach. On the friend’s Map, enable **Show friends on map**. Tap the marker or list row for the profile, last update, messaging, directions and meetup controls.
3. On the first account tap **Stop sharing**. The API removes access immediately. The viewer refreshes every 10 seconds while the sheet or markers are active and hides areas at their announced expiration. To demonstrate a relationship change, unfollow or block a fixture account and reopen the Friends sheet.
4. On Map, search for **Issam Fares Library Learning Center**, select it and select **Directions**. Choose **Main Gate** as the starting place. Reopen search to show the recent destination and route. Select the route to restore its endpoints. Use its remove control or **Clear all** to demonstrate history management.
5. Open a destination’s details and tap **Share**. Choose an eligible conversation. On the recipient’s conversation card, tap **Open on map** and **Get directions**. The latter uses the recipient’s location when available.
6. Tap **Meet up** from a destination or from a friend’s details. Choose the place and mutual friend, optionally set a time and note, and send. On the recipient’s card tap **Accept** or **Decline**. The sender can cancel a pending or accepted invitation. Use another invitation to demonstrate the remaining response. The card opens the same public meeting point for both participants.
7. Use the existing opt-in debug `MAP_DEMO_MODE=true` build and a supported preview to demonstrate the walking simulation. Simulated fixes never update Campus Friends. Production live navigation retains its field-confirmation requirement.

## API integration

The matching backend change is migration `0024_campus_social.sql`. It adds one current sharing row per user and an optional campus card on `chat_message`. The campus endpoint and card payloads are documented in the backend `docs/campus-social.md`. Apply the migration through the existing migration runner before starting the corresponding API in a test environment.
