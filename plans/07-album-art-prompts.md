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

- The painting reaches all four edges, without a white border.
- One scene per picture, not a collage, and the right shape (picture 7 is wide).
- No text, letters or signature, also not on signs, books, jars and envelopes.
- Outlines are closed and no big area is empty.
- Faces, hands, legs and wings look right at full size.
- Grand Canvas only: left, middle and right are equally busy.

# Album 1: Pocket Dragons

```text
You are illustrating "Pocket Dragons", a set of 7 pictures for a paint-by-number app. Generate all 7 now, in this one reply, as 7 separate full-size image files, in the order of the list. Each file shows one scene only, never a collage or a grid. All 7 must look like the work of one artist, with the same line weight, coloring and level of finish.

STYLE FOR ALL 7: In rich ink and gouache style, like a fine fantasy novel cover, with dramatic directional light and deep, saturated color. Small wild dragons live hidden in the human world. Every picture shows a DIFFERENT species, with its own body shape, head, wings, skin and color, as described. Never repeat a dragon design. Every dragon is caught in the middle of an action, with a strong, twisting pose and a clear little story; none is just sitting, lying or posing. Every picture also has a different camera angle, place and light. The dragons are believable, elegant animals with narrow heads, small sharp eyes and large, clear scale plates. Sophisticated illustration for adults, not a children's book: no cartoon faces, no oversized eyes or heads, no blush cheeks, no toy-like shapes. The painting is full bleed: the scene itself continues past all four edges and fills every corner with color. No white border, frame, paper margin, vignette or unpainted edge. Clean, thin, dark, closed ink outlines around every object, with flat, clearly separated color areas and only soft shading inside them. Avoid tiny specks, hair-thin patterns, dense leaves, fog, blur, large empty areas and glow without outlines. No text, letters, numbers, logos, signature or watermark anywhere. Do not write the picture's title in the image.

PICTURES 1 TO 6: vertical 3:4 portrait. One large, clear main subject that fills much of the picture, with a detailed setting around it: roughly 180 separate, medium-sized colorable shapes.

1. The Kitchen Thief: A lean, wingless, moss-green dragon with a striped lizard body and a ringed tail races along a high kitchen shelf with a stolen string of sausages in its jaws, knocking over copper pans and jars, while a ginger cat leaps after it. Seen from below, with hanging herbs, patterned tiles, a stove and falling lemons. Bright morning light.
2. The Glassblower's Furnace: A stocky, armored, ember-orange dragon with a broad horned head and short wings braces its claws on a brick furnace and blows a thick, outlined stream of fire into it, while a glassblower turns a glowing vase on a long pipe. Seen from the side, with shelves of colored glass bottles, tongs, bellows and hanging glass globes. Hot orange light against deep blue shadow.
3. The Rose Window: A long, ribbon-thin, ivory and gold dragon with four narrow wings and a feathered crest spirals upward through a cathedral, right in front of a huge round stained-glass window. Seen from far below, looking up past stone arches, carved columns, hanging lamps and startled doves. The window is made of large panes in ruby, sapphire, emerald and amber.
4. The Moth Hunt: A leaf-shaped dragon with wide green and pink wings like petals and a slim body like a mantis leaps with claws stretched out to catch a giant patterned moth in a glasshouse at night. Seen close up at eye level, with large orchids, pitcher plants, broad leaves, a tipping flower pot, iron window frames and a full moon behind the glass.
5. The Library Guardian: A garnet-purple dragon with folded bat wings, swept-back horns and a very long tail prowls along the top of a carved bookcase, its tail winding down past the shelves, leaning out to watch the room below, with plain leather books, a brass globe, a ladder, a reading lamp, a bust and an arched window. The books and their spines have no writing.
6. The Koi Raid: A sleek, finned, teal and silver dragon with webbed feet, an eel-like tail and whiskers dives under water and twists after a group of large red, white and gold koi that scatter in all directions. Seen from under the water, with big outlined bubbles, lily pads and lotus stems overhead, smooth stones, a sunken stone lantern and the arch of a garden bridge above the surface.

PICTURE 7: wide 16:9 landscape panorama, much richer in detail: roughly 800 separate, medium-sized colorable shapes spread evenly from left to right, with interesting things to find in every third of the picture and one clear focal point near the center.

7. The Great Migration: The day the dragons return to an old harbor city at golden hour. Many dragons of clearly different species fill the picture, all busy: a huge horned copper dragon lands on the cathedral dome in the center and tiles fly loose, thin ribbon dragons race between towers, finned dragons burst from the harbor and steal fish from a boat, small green ones raid a fruit market, two fight over a weather vane, one drags away a washing line and another feeds its young in a bell tower. People watch from balconies, bridges and stairs. Tiled roofs, awnings, sailing ships and rounded clouds.
```

**File names:**

1. `pack_pocket_dragons_kitchen_thief`
2. `pack_pocket_dragons_glassblower`
3. `pack_pocket_dragons_rose_window`
4. `pack_pocket_dragons_moth_hunt`
5. `pack_pocket_dragons_library`
6. `pack_pocket_dragons_koi_raid`
7. `pack_pocket_dragons_boss`

# Album 2: Lantern Night Market

```text
You are illustrating "Lantern Night Market", a set of 7 pictures for a paint-by-number app. Generate all 7 now, in this one reply, as 7 separate full-size image files, in the order of the list. Each file shows one scene only, never a collage or a grid. All 7 must look like the work of one artist, with the same line weight, coloring and level of finish.

STYLE FOR ALL 7: In rich ink and gouache style, like a dramatic film scene, with deep, saturated color: ink-blue and plum night against red, orange, jade and gold. Every picture catches one exciting moment in the middle of the action and tells a clear little story; nobody is just sitting, standing or posing. Every picture has a different camera angle, place, light and main color. People are adults of different ages with natural proportions, expressive faces and different clothes, never the same person twice. Lanterns, steam, fire and water are drawn as solid outlined shapes. Every sign and banner is plain or shows only a simple picture of food. Sophisticated illustration for adults, not a children's book: no cartoon faces, no oversized eyes or heads, no blush cheeks, no toy-like shapes. The painting is full bleed: the scene itself continues past all four edges and fills every corner with color. No white border, frame, paper margin, vignette or unpainted edge. Clean, thin, dark, closed ink outlines around every object, with flat, clearly separated color areas and only soft shading inside them. Avoid tiny specks, hair-thin patterns, dense leaves, fog, blur, large empty areas and glow without outlines. No text, letters, numbers, logos, signature or watermark anywhere. Do not write the picture's title in the image.

PICTURES 1 TO 6: vertical 3:4 portrait. One large, clear main subject that fills much of the picture, with a detailed setting around it: roughly 180 separate, medium-sized colorable shapes.

1. The Dumpling Rush: A cook in a rolled-up jacket whips the lid off a swaying tower of bamboo steamers while balancing three plates along one arm, big curls of steam rolling up around the tower. Seen from low at the counter edge, with large dumplings in front, sauce bowls, reaching hands with chopsticks, a striped awning and red lanterns overhead. Hot red and cream light.
2. The Noodle Puller: A strong noodle master swings a long loop of thick, rope-like dough high over the head while flames leap from a wok behind and an assistant ducks under it. Seen from the front, close up, with flying flour in a few outlined puffs, bowls of egg and vegetables, hanging ladles, stacked bowls and a half-curtain. Orange firelight against deep teal.
3. The Fruit Boat: A fruit seller standing in a narrow wooden boat tosses a pineapple up to a customer who leans down from a stone bridge, while the boat rocks and mangoes roll. Seen from above on the bridge, with crates of dragon fruit, oranges, starfruit and cut watermelon, a woven hat, a cat in the bow, other boats and large outlined lantern reflections in jade water.
4. The Sugar Dragon: An old candy maker pulls a glossy ribbon of molten sugar into a rearing amber dragon on a stick, the last curl of its tail still stretching from the pot. Seen in extreme close-up past a rack of finished sugar birds, fish and horses, with copper pots, jars of colored sweets, candied fruit skewers and amazed faces behind. Golden light against plum purple.
5. Tea in the Storm: A sudden gust flips the big patterned umbrella of a tea cart inside out while its owner calmly pours a long arc of tea from a long-spouted copper kettle into a cup held by a laughing customer. Seen from street level, tilted, with clay teapots, flying paper napkins, swinging lanterns, a running couple under a coat, wet paving stones and large outlined puddles. Cool blue rain with small warm lights.
6. The Lantern Workshop: A lantern maker on a tall ladder wrestles the giant paper head of a fish lantern into place while an apprentice paints its huge scales below. Seen from straight above, looking down into the crowded workshop, with lanterns shaped like a lotus, a crane, a goat and a moon, paint pots, brushes, bamboo hoops, paper rolls and a tipping stool. Many bright paper colors on dark wood.

PICTURE 7: wide 16:9 landscape panorama, much richer in detail: roughly 800 separate, medium-sized colorable shapes spread evenly from left to right, with interesting things to find in every third of the picture and one clear focal point near the center.

7. The Dragon Dance: The wildest minute of the night market, seen from a rooftop. A long red and gold dragon dance bursts over a stone bridge in the center, its head rearing up over the crowd. On the left a wok flares, a noodle master swings dough, a dumpling tower topples and a thief monkey runs off with a mango. On the right drummers play on a boat, acrobats climb poles, a lantern seller loses a bunch of lanterns to the wind and a couple shares noodles on a balcony. Tiled roofs, striped awnings, canal boats and strings of large lanterns across the whole width.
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

STYLE FOR ALL 7: In rich ink and gouache style, like a classic romantic film poster, with deep, saturated color: raspberry, rose, wine red and coral against teal, cream and gold. Every picture catches one exciting moment in the middle of the action and tells a clear little story; nobody is just sitting, standing or posing. Every picture has a different camera angle, place, light and main color. Every couple is a different pair of elegant adults of different ages and looks, with natural proportions and 1950s clothes. The mood is witty, warm and grown-up, not sugary: no cupids, no hearts floating in the air. Every shop sign and letter is blank or shows only a simple picture. Sophisticated illustration for adults, not a children's book: no cartoon faces, no oversized eyes or heads, no blush cheeks, no toy-like shapes. The painting is full bleed: the scene itself continues past all four edges and fills every corner with color. No white border, frame, paper margin, vignette or unpainted edge. Clean, thin, dark, closed ink outlines around every object, with flat, clearly separated color areas and only soft shading inside them. Avoid tiny specks, hair-thin patterns, dense leaves, fog, blur, large empty areas and glow without outlines. No text, letters, numbers, logos, signature or watermark anywhere. Do not write the picture's title in the image.

PICTURES 1 TO 6: vertical 3:4 portrait. One large, clear main subject that fills much of the picture, with a detailed setting around it: roughly 180 separate, medium-sized colorable shapes.

1. The Chocolatier's Window: A chocolatier leans far into the shop window to save a toppling tower of truffles while a well-dressed stranger outside presses both hands to the glass, and their eyes meet. Seen from inside the shop, with tiered stands, copper pots, open chocolate boxes, ribbon rolls, molds, a marble counter and the evening street behind the glass. Warm brown and gold against dusk blue.
2. The Runaway Flowers: A flower cart breaks loose and races down a steep cobbled lane, spilling roses, peonies, tulips and sunflowers, while the florist runs after it and a passer-by leaps to catch the handle. Seen from low at the bottom of the hill, the cart coming toward the viewer, with tumbling buckets, shuttered houses, balconies and a jumping dog. Bright noon light.
3. The Lost Letters: The wind bursts open the round window of an old post office and blank envelopes whirl through the room; a postal clerk high on a rolling ladder and a customer below both reach for the same one with a red wax seal. Seen from below, with a wall of wooden pigeonholes, brass scales, parcels tied with ribbon, a stamp rack and white doves flying in. Shafts of outlined golden light against deep green walls.
4. The Tandem: A couple flies over the top of a humpbacked bridge on a red tandem bicycle, both wheels off the ground, a scarf streaming, the front rider delighted and the back rider horrified. Seen from the side and slightly below, with a picnic basket popping open, bread and oranges in the air, geese scattering, a canal, blossoming trees and tall painted houses. Fresh spring morning.
5. The Rooftop Dance: A couple dances a sweeping tango on a tiled rooftop terrace at dusk, her wine-red dress swirling into huge folds, a candlelit table beside them just knocked over by a cat. Seen from above at an angle, with patterned floor tiles, a record player, potted lemon trees, a string of large lamps, chimneys and the city's roofs falling away below. Violet and coral sky.
6. The Swan Escape: Two swans burst into flight from a pond right beside a tipping rowboat, where a couple under a parasol grab each other to stay in. Seen from water level, wings filling the top of the picture, with big outlined splashes, a floating straw hat, an oar, giant water lilies, irises, an arched iron bridge and a white pavilion. Emerald green, white and pink.

PICTURE 7: wide 16:9 landscape panorama, much richer in detail: roughly 800 separate, medium-sized colorable shapes spread evenly from left to right, with interesting things to find in every third of the picture and one clear focal point near the center.

7. The Lane at Festival Time: The evening of the flower festival on a curving old lane, full of small love stories. In the center a couple dances on the rim of a flower-covered fountain while a brass band plays. On the left the flower cart runs away, the chocolatier hands a box through the window, and someone climbs a ladder to a balcony with a rose in the teeth. On the right a tandem splits the crowd, letters blow from the post office, an old couple kisses under an awning, a waiter juggles a falling cake and two dogs tangle their owners' leads. Balconies, awnings, striped umbrellas, flower garlands, rooftops and a stone bridge across the whole width.
```

**File names:**

1. `pack_sweetheart_lane_chocolate`
2. `pack_sweetheart_lane_florist`
3. `pack_sweetheart_lane_post_office`
4. `pack_sweetheart_lane_tandem`
5. `pack_sweetheart_lane_rooftop`
6. `pack_sweetheart_lane_swans`
7. `pack_sweetheart_lane_boss`

# Album 4: Dinosaur Valley

```text
You are illustrating "Dinosaur Valley", a set of 7 pictures for a paint-by-number app. Generate all 7 now, in this one reply, as 7 separate full-size image files, in the order of the list. Each file shows one scene only, never a collage or a grid. All 7 must look like the work of one artist, with the same line weight, coloring and level of finish.

STYLE FOR ALL 7: In rich ink and gouache style, like a dramatic film scene, with dramatic directional light and deep, saturated color. Every picture catches one exciting moment in the middle of the action and tells a clear little story; nobody is just sitting, standing or posing. Every picture has a different camera angle, place, light and main color. Every picture shows a DIFFERENT species with its own body, skin pattern and colors. The dinosaurs are powerful, anatomically believable wild animals with natural proportions, small eyes and large, clear skin patterns, never smiling. Sophisticated illustration for adults, not a children's book: no cartoon faces, no oversized eyes or heads, no blush cheeks, no toy-like shapes. The painting is full bleed: the scene itself continues past all four edges and fills every corner with color. No white border, frame, paper margin, vignette or unpainted edge. Clean, thin, dark, closed ink outlines around every object, with flat, clearly separated color areas and only soft shading inside them. Avoid tiny specks, hair-thin patterns, dense leaves, fog, blur, large empty areas and glow without outlines. No text, letters, numbers, logos, signature or watermark anywhere. Do not write the picture's title in the image.

PICTURES 1 TO 6: vertical 3:4 portrait. One large, clear main subject that fills much of the picture, with a detailed setting around it: roughly 180 separate, medium-sized colorable shapes.

1. The Canopy Giant: An enormous long-necked dinosaur with blue-green skin and ochre bands rears up on its hind legs and rips down a branch, throwing a flock of bright feathered gliders into the air. Seen from high in the treetops, looking down its neck to the lake and its calf far below, with giant leaves, red cones, hanging vines and layered hills. Clear early sunlight.
2. The River Crossing: A triceratops mother with a blazing red and cream patterned frill plunges through a rushing river, shielding her calf with her body as a huge crocodile lunges from the side. Seen from water level, with big outlined waves and splashes, floating logs, smooth boulders, giant ferns and the rest of the herd on the bank. Stormy teal with a break of yellow light.
3. The Egg Thief: A crested, violet and gold duck-billed mother swings around with a loud call as a small striped raptor leaps away with a speckled egg in its claws, while two babies break from their shells. Seen from inside the nest, looking up, with large patterned eggs in front, woven branches, broad leaves, night flowers and a huge full moon. Moonlit blue and silver.
4. The Cliff Divers: Three pterosaurs with wide wings patterned in orange, black and turquoise dive straight down a sea cliff, the first one snatching a fish from the top of a wave while another tries to steal it. Seen from above, looking down past their backs, with nests on ledges, colored rock bands, sea stacks and large outlined waves. Bright noon.
5. The Clash in the Meadow: A stegosaurus with huge plates patterned in coral and yellow swings its spiked tail at two feathered, black and white striped hunters, one leaping over the tail and one thrown back into the flowers. Seen from the side, low among big blossoms, with cycads, broken branches, butterflies bursting upward and a smoking volcano. Low orange evening sun.
6. The Hunter in the Falls: A massive tyrannosaurus with dark green skin, rust-red stripes and a crest of feathers crashes through a waterfall straight toward the viewer, jaws open, sheets of water breaking over its shoulders. Seen from the front, very low, with small bird-like dinosaurs scattering, mossy boulders, orchids, hanging roots and giant ferns. Deep jungle green with one shaft of gold light.

PICTURE 7: wide 16:9 landscape panorama, much richer in detail: roughly 800 separate, medium-sized colorable shapes spread evenly from left to right, with interesting things to find in every third of the picture and one clear focal point near the center.

7. The Great Stampede: The volcano wakes and the whole valley moves, at a fiery sunrise. In the center long-necked giants wade a wide river, a calf riding the current between them. On the left a triceratops herd charges past a waterfall, a duck-billed mother carries a baby from her nest and raptors leap from log to log. On the right a tyrannosaurus roars from a rock, stegosaurs push through flowers, armored dinosaurs shove a fallen tree and turtles slide off a bank. Pterosaurs of several patterns sweep across the sky between rounded, outlined smoke clouds. Giant ferns, palms, colored cliffs and lava streams across the whole width.
```

**File names:**

1. `pack_dinosaur_valley_long_neck`
2. `pack_dinosaur_valley_triceratops`
3. `pack_dinosaur_valley_nest`
4. `pack_dinosaur_valley_pterosaurs`
5. `pack_dinosaur_valley_stegosaurus`
6. `pack_dinosaur_valley_t_rex`
7. `pack_dinosaur_valley_boss`
