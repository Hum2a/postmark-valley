# Achievements — draft list (20)

Draft only: Steam achievements need a Steam page/App ID, which is **not**
authorised yet. Names/descriptions/icon ideas are original. Rules: no
missable-only achievements without warning (the week can be replayed and
free roam continues after the ending, so everything below stays earnable);
nothing that rewards rushing, failing, or being unkind.

| # | Name | Unlock | Icon idea |
|---|---|---|---|
| 1 | First Round | Deliver your first parcel | Envelope with a rose stamp |
| 2 | Postman Pat-ience | Finish Day 1 | Satchel, slightly overfull |
| 3 | Bridge Weather | Use Brook Bridge while the riverside path is flooded | Bridge over blue water |
| 4 | Garden Gate | Earn Mabel's shortcut | Open gate, roses either side |
| 5 | Known Face | Reach trust stage 2 with any resident | Waving hand |
| 6 | One of Us | Reach trust stage 3 with any resident | Two mugs of tea |
| 7 | Village Regular | Trust stage 2 with every resident | Ring of cottage doors |
| 8 | Every Door | Deliver to all 13 homes at least once | Map with 13 pins |
| 9 | Season Ticket | Ride in all four seasons | Four-leaf circle: blossom, sun, leaf, snow |
| 10 | Across the Pond | Cross the frozen Mill Pond in winter | Skate-track curl on ice |
| 11 | Slow and Steady | Climb the icy hill path in winter without respawning | Hill with a careful dotted line |
| 12 | Bell Ringer | Ring the bell 100 times | Brass bell, motion lines |
| 13 | Someone Waved Back | Get waved at by Ruth (she always waves) | Hand over a bridge |
| 14 | Stamp Collector | Find 10 lost stamps | Album page, half full |
| 15 | Full Album | Find every lost stamp | Album page, complete |
| 16 | Sorted | Sort the morning mail without an auto-sort | Pigeonholes, all labelled |
| 17 | Helping Hand | Complete 5 resident requests | Parcel with a heart sticker |
| 18 | Weather Book | Finish the week (final delivery) | Notebook with a bicycle on the cover |
| 19 | Free Roam | Ride after the ending, just because | Open lane, evening lamps |
| 20 | New Postmark | Start a second week (New Game+) | Fresh stamp, rose-bridge-bicycle |

Notes for implementation (later, with Steam prep): unlocks should fire from
the same signals the game already emits (delivered, trust, season, stamps,
requests); keep a local list so the web build can show them too; never gate
story content behind achievements. Counts (100 bells, 10 stamps, 5 requests)
are starting points to tune against playtest data (#88), not promises.
