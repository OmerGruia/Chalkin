# Launch album art prompts

4 prompts, one per album. Each makes 7 pictures: 6 paintings and 1 Grand Canvas. Plan: [06-playtest-features.md](06-playtest-features.md).
Text only, no reference images needed.

## How to work

1. Start a new Gemini chat for each album and paste its whole prompt. It makes all 7 pictures.
2. If it stops early, write `continue with the remaining pictures`.
3. If a picture is wrong, write what to fix, for example `picture 3 again, without writing on the sign`.
4. Download on the iPhone at full size. Put the files in `pipeline-python/raw_art/dropoff/` with the names listed under the prompt.

**Paintings:** portrait 3:4, at least 1500x2000. **Grand Canvas:** landscape 16:9, at least 2560x1440.

**Look at each one before sending:**

- One scene per picture, not a collage, and the right shape (picture 7 is wide).
- No text, letters or signature, also not on signs, books, jars and envelopes.
- Outlines are closed and no big area is empty.
- Faces, hands, legs and wings look right at full size.
- Grand Canvas only: left, middle and right are equally busy.

# Album 1: Pocket Dragons

```text
You are illustrating "Pocket Dragons", a set of 7 pictures for a paint-by-number app. Generate all 7 now, in this one reply, as 7 separate full-size image files, in the order of the list. Each file shows one scene only, never a collage or a grid. All 7 must look like the work of one artist, with the same line weight, coloring and level of finish.

STYLE FOR ALL 7: In refined natural-history ink and gouache style, like a vintage field guide, with warm window light and a palette of deep moss green, copper, antique gold, garnet and dusk blue. The dragons are small, elegant, believable wild animals, about the size of a cat: slender bodies, long necks and tails, narrow heads, small sharp eyes, folded leathery wings and large, clear scale plates. They behave like cats or hawks, calm and proud, never smiling, never dressed and never doing human things. Sophisticated illustration for adults, not a children's book: no cartoon faces, no oversized eyes or heads, no blush cheeks, no toy-like shapes. Full scene edge to edge, no border, frame or paper margin. Clean, thin, dark, closed ink outlines around every object, with flat, clearly separated color areas and only soft shading inside them. Avoid tiny specks, hair-thin patterns, dense leaves, fog, blur, large empty areas and glow without outlines. No text, letters, numbers, logos, signature or watermark anywhere. Do not write the picture's title in the image.

PICTURES 1 TO 6: vertical 3:4 portrait. One large, clear main subject that fills much of the picture, with a detailed setting around it: roughly 180 separate, medium-sized colorable shapes.

1. The Porcelain Cup: A slender moss-green dragon coiled around a fine porcelain teacup, asleep with its chin on the rim and its wings folded, on a dark wooden table with a silver teapot, a honey jar, cut lemons, an open tea tin without a label, a linen cloth and a patterned curtain beside a tall window.
2. Keeper of the Hearth: A copper-red dragon stretched along a stone hearth in front of a fire, one wing half open to the warmth, with carved mantel panels, brass fire tools, stacked logs, a patterned rug, a leather armchair, candlesticks and a clock without numbers.
3. The Jewel Box: A deep blue dragon curled possessively around an open carved jewel box, looking straight at the viewer, with large cut gems, strings of pearls, gold rings, a hand mirror, perfume bottles, a velvet drape and a dressing table.
4. The Hatching: A golden dragon hatchling breaking out of a large patterned egg in a nest of moss and copper wire, its mother's long neck and head curving protectively around it, on a greenhouse bench with clay pots, orchids, broad-leaved plants and garden tools.
5. The Library Guardian: A garnet-purple dragon draped along the top of a carved bookcase, its tail hanging down past the shelves, watching the room, with plain leather books, a brass globe, a ladder, a reading lamp, a bust and an arched window. The books and their spines have no writing.
6. The Garden Fountain: A teal dragon perched on the edge of an old tiered stone fountain, lowering its neck to drink, wings half spread for balance, with large water lilies, koi, climbing roses, carved stone panels, cypress trees and an iron garden gate.

PICTURE 7: wide 16:9 landscape panorama, much richer in detail: roughly 800 separate, medium-sized colorable shapes spread evenly from left to right, with interesting things to find in every third of the picture and one clear focal point near the center.

7. The Dragon Cliffs: A wild dragon colony on sea cliffs at golden hour: many slender dragons of different colors nesting on ledges, gliding between rock towers and sunning on ruins, one great old copper dragon on a broken stone arch in the center, nests with large patterned eggs, an abandoned watchtower and stairs, waterfalls, wild flowers, layered rock, a small sailing ship and outlined waves below.
```

**File names:**

1. `pack_pocket_dragons_teacup`
2. `pack_pocket_dragons_hearth`
3. `pack_pocket_dragons_jewel_box`
4. `pack_pocket_dragons_hatchling`
5. `pack_pocket_dragons_library`
6. `pack_pocket_dragons_fountain`
7. `pack_pocket_dragons_boss`

# Album 2: Lantern Night Market

```text
You are illustrating "Lantern Night Market", a set of 7 pictures for a paint-by-number app. Generate all 7 now, in this one reply, as 7 separate full-size image files, in the order of the list. Each file shows one scene only, never a collage or a grid. All 7 must look like the work of one artist, with the same line weight, coloring and level of finish.

STYLE FOR ALL 7: In rich ink and gouache style, with a deep blue evening behind warm red, orange and gold. Lanterns are drawn as solid outlined shapes. Every sign and banner is plain or shows only a simple picture of food. Sophisticated illustration for adults, not a children's book: no cartoon faces, no oversized eyes or heads, no blush cheeks, no toy-like shapes. Full scene edge to edge, no border, frame or paper margin. Clean, thin, dark, closed ink outlines around every object, with flat, clearly separated color areas and only soft shading inside them. Avoid tiny specks, hair-thin patterns, dense leaves, fog, blur, large empty areas and glow without outlines. No text, letters, numbers, logos, signature or watermark anywhere. Do not write the picture's title in the image.

PICTURES 1 TO 6: vertical 3:4 portrait. One large, clear main subject that fills much of the picture, with a detailed setting around it: roughly 180 separate, medium-sized colorable shapes.

1. Dumpling Steam: A focused cook at a dumpling stall lifting the lid from a tall stack of round bamboo steamers, with plates of large dumplings, sauce bowls, chopsticks in a jar, a striped awning and round paper lanterns. Steam is drawn as a few big outlined curls.
2. Noodle Counter: A cozy noodle counter seen from the front, with a big bowl of noodles, egg and vegetables in the foreground, a cook tossing a wok behind it, wooden stools, hanging ladles, stacked bowls, a cloth half-curtain and lanterns.
3. The Fruit Stall: A night fruit stall with neat piles of large dragon fruit, mangoes, pineapples, oranges and cut watermelon in crates, a smiling seller with a woven hat, a hanging scale, paper bags, a cat under the table and lanterns above.
4. Candy Maker: An older candy maker shaping an animal from golden sugar on a stick at a wooden cart, with a rack of finished sugar rabbits, fish and birds, candied fruit skewers, jars of colored sweets, and two excited children watching.
5. Tea Cart in the Rain: A small wooden tea cart under a large patterned umbrella on a rainy evening, with a copper kettle, clay teapots, cups, tea tins without labels, a seller pouring tea, a customer with a paper umbrella and big outlined puddles that reflect lanterns.
6. Lantern Workshop: A lantern maker at a workbench finishing a large fish-shaped paper lantern, surrounded by hanging lanterns shaped like a rabbit, a lotus, a goat and a star, with bamboo strips, paint pots, brushes, paper rolls and an open shutter to the market street.

PICTURE 7: wide 16:9 landscape panorama, much richer in detail: roughly 800 separate, medium-sized colorable shapes spread evenly from left to right, with interesting things to find in every third of the picture and one clear focal point near the center.

7. The Whole Market: A night market street seen from slightly above: rows of food stalls with striped awnings, dumpling steamers, fruit piles, noodle counters, tea carts and candy carts, families at small tables, a long dragon dance winding through the center, a stone bridge over a canal with small boats, tiled roofs, and strings of large round lanterns across the whole width.
```

**File names:**

1. `pack_night_market_dumplings`
2. `pack_night_market_noodles`
3. `pack_night_market_fruit`
4. `pack_night_market_candy`
5. `pack_night_market_tea_cart`
6. `pack_night_market_lantern_maker`
7. `pack_night_market_boss`

# Album 3: Sweetheart Lane

```text
You are illustrating "Sweetheart Lane", a set of 7 pictures for a paint-by-number app. Generate all 7 now, in this one reply, as 7 separate full-size image files, in the order of the list. Each file shows one scene only, never a collage or a grid. All 7 must look like the work of one artist, with the same line weight, coloring and level of finish.

STYLE FOR ALL 7: In soft romantic watercolor and ink style, with a palette of rose, raspberry red, cream, peach and fresh green. Sophisticated illustration for adults, not a children's book: no cartoon faces, no oversized eyes or heads, no blush cheeks, no toy-like shapes. Full scene edge to edge, no border, frame or paper margin. Clean, thin, dark, closed ink outlines around every object, with flat, clearly separated color areas and only soft shading inside them. Avoid tiny specks, hair-thin patterns, dense leaves, fog, blur, large empty areas and glow without outlines. No text, letters, numbers, logos, signature or watermark anywhere. Do not write the picture's title in the image.

PICTURES 1 TO 6: vertical 3:4 portrait. One large, clear main subject that fills much of the picture, with a detailed setting around it: roughly 180 separate, medium-sized colorable shapes.

1. The Chocolate Window: The display window of an old chocolate shop with heart-shaped boxes of chocolates, tiered stands of truffles, a chocolate fountain, wrapped gifts with big ribbons, a striped awning, flower boxes and a small dog looking in from the street.
2. The Florist's Bench: A florist tying a big bouquet of roses, peonies and tulips at a wooden workbench, with ribbon rolls, wrapping paper, buckets of large flowers, a watering can, scissors, hanging baskets and an open door to a sunny lane.
3. Love Letters: The counter of a tiny old post office with a stack of blank envelopes with red wax seals, a brass scale, bundles tied with ribbon, a wall of wooden pigeonholes, a red mailbox, a vase of roses and a white dove carrying an envelope. All letters are blank.
4. Tandem Bicycle: A happy couple riding a red tandem bicycle down a cobbled lane, with a front basket full of flowers, a small dog in the back basket, blossoming trees, cottage doors, window boxes and a picket fence.
5. Table for Two: A small round cafe table for two on a flower-covered balcony, with a strawberry cake, two glasses, a tea set, candles in holders, a rose in a vase, two cushioned iron chairs, a sleeping cat, and rooftops at sunset behind.
6. Swans on the Pond: Two white swans on a park pond with their necks forming a heart, surrounded by large water lilies, with a little arched bridge, a rowboat with cushions, a willow drawn with a few broad branches, tulip beds and a white gazebo.

PICTURE 7: wide 16:9 landscape panorama, much richer in detail: roughly 800 separate, medium-sized colorable shapes spread evenly from left to right, with interesting things to find in every third of the picture and one clear focal point near the center.

7. The Lane in Bloom: A curving cobbled lane in full bloom with every shop open: chocolate shop, florist, post office, bakery, hat shop and cafe terrace, a flower-covered fountain in the center, couples dancing to a small band, a tandem bicycle, a flower cart, a horse carriage, balconies, gift boxes, doves and a stone bridge at one end. Shop signs show only simple pictures.
```

**File names:**

1. `pack_sweetheart_lane_chocolate`
2. `pack_sweetheart_lane_florist`
3. `pack_sweetheart_lane_post_office`
4. `pack_sweetheart_lane_tandem`
5. `pack_sweetheart_lane_table_for_two`
6. `pack_sweetheart_lane_swans`
7. `pack_sweetheart_lane_boss`

# Album 4: Dinosaur Valley

```text
You are illustrating "Dinosaur Valley", a set of 7 pictures for a paint-by-number app. Generate all 7 now, in this one reply, as 7 separate full-size image files, in the order of the list. Each file shows one scene only, never a collage or a grid. All 7 must look like the work of one artist, with the same line weight, coloring and level of finish.

STYLE FOR ALL 7: In classic nature-book watercolor and ink style, with a palette of fern green, terracotta, ochre, teal and warm sunrise pink. The dinosaurs are calm, majestic, anatomically believable wild animals with natural proportions and large, clear skin patterns. Sophisticated illustration for adults, not a children's book: no cartoon faces, no oversized eyes or heads, no blush cheeks, no toy-like shapes. Full scene edge to edge, no border, frame or paper margin. Clean, thin, dark, closed ink outlines around every object, with flat, clearly separated color areas and only soft shading inside them. Avoid tiny specks, hair-thin patterns, dense leaves, fog, blur, large empty areas and glow without outlines. No text, letters, numbers, logos, signature or watermark anywhere. Do not write the picture's title in the image.

PICTURES 1 TO 6: vertical 3:4 portrait. One large, clear main subject that fills much of the picture, with a detailed setting around it: roughly 180 separate, medium-sized colorable shapes.

1. Long-Neck Lake: A huge long-necked dinosaur drinking from a clear lake with its calf beside it, with large ferns, water lilies, smooth rocks, a dragonfly, tall palm-like trees and layered hills at sunrise.
2. Triceratops Family: A triceratops mother with a colorful patterned frill walking with two babies through giant ferns, with big mushrooms, broad-leaved plants, flowers, a fallen log and a stream with stepping stones.
3. The Hatching Nest: A round nest with large speckled eggs, two baby dinosaurs hatching, the watchful head of a duck-billed parent leaning in from above, with broad leaves, ferns, flowers and pebbles.
4. Cliff Gliders: Three pterosaurs with wide, colorful patterned wings gliding beside a tall sea cliff, with a nest on a ledge, layered rock bands, clumps of large plants, sea stacks, outlined waves and a few big rounded clouds.
5. Stegosaurus Meadow: A stegosaurus with large, brightly patterned back plates standing in a flower meadow, small feathered dinosaurs around its feet, butterflies, cycads, big round stones and a distant volcano with one rounded puff of smoke.
6. The Feathered Hunter: A powerful tyrannosaurus with colorful feathers on its head and back stepping through a jungle stream, a little bird-like dinosaur riding on its back, with hanging vines, giant leaves, orchids, mossy rocks and a waterfall.

PICTURE 7: wide 16:9 landscape panorama, much richer in detail: roughly 800 separate, medium-sized colorable shapes spread evenly from left to right, with interesting things to find in every third of the picture and one clear focal point near the center.

7. The Great Valley: The whole dinosaur valley at sunrise: a long-necked herd crossing a river in the center, a waterfall and nesting ground on the left, triceratops and stegosaurus in a flower meadow, duck-billed dinosaurs at a lake, a tyrannosaurus on a rocky hill on the right, pterosaurs above, giant ferns, palm-like trees and a volcano with rounded smoke clouds.
```

**File names:**

1. `pack_dinosaur_valley_long_neck`
2. `pack_dinosaur_valley_triceratops`
3. `pack_dinosaur_valley_nest`
4. `pack_dinosaur_valley_pterosaurs`
5. `pack_dinosaur_valley_stegosaurus`
6. `pack_dinosaur_valley_t_rex`
7. `pack_dinosaur_valley_boss`
