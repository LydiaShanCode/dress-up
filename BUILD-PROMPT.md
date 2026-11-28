# Build prompt: "Dress Up", a 2D digital closet on a model of you

Hand this whole document to an AI coding agent (Claude Code or similar), together with your own photos and measurements. It describes the finished product, the pipeline, the exact image-model prompts, and the lessons that cost real iterations. Follow it as written; where it says **do not**, that is a mistake someone already made.

---

## 1. What you are building

A website with **one photo-real cutout of the user, standing, centered**, and a **closet** of clothing items that snap onto her. Clothes are saved as **transparent layers**, so after an item is generated once, putting it on, taking it off and swapping it is instant and free. Nothing is regenerated when the user changes outfits.

- **Add items by dropping a product link** from a shopping tab, **dropping or pasting a screenshot**, or dragging an image onto the page. No confirm dialog: the user knows each new item costs a small AI charge.
- **Drag a closet card onto the model to wear it, drag a worn item back onto the closet to take it off.** A click also toggles. Dropping a worn item anywhere else snaps it back on, so nothing comes off by accident.
- Item types ("slots"): hat, eyewear, top, bottom, shoes. Stacking order (back to front): shoes, bottom, top, eyewear, hat.
- It runs **locally** (a Vite dev server on the user's computer). The image-model API key lives in a git-ignored `.env`, never in the browser, and the user's personal photos are never committed.

## 2. Inputs you need from the user

1. **A short video or several full-body photos** (front, sides, back) to judge proportions, plus **a clear selfie** for the face.
2. **Measurements**: height, weight, bust, ribcage, waist, stomach, hip, thigh, calf, upper arm, shoulder length, torso length, arm length, inner and outer leg length (inches).
3. **A Gemini API key with billing enabled** (the free tier has no image output). Ask the user to put it in `.env` themselves as `GEMINI_API_KEY=...`; **never** ask them to paste it into chat, and never print it.
4. Their wishes for the **base look** (outfit, hair, pose). Defaults below.

## 3. Stack and layout

- **Vite** (vanilla JS, no framework), plain CSS, one page.
- **Python 3 venv** with `opencv-python-headless`, `numpy`, `pillow`, `onnxruntime`, `rembg`. Use prebuilt wheels (`pip install --only-binary=:all:`); building OpenCV from source takes ~10 minutes.
- **Image model:** Google's Nano Banana family through the REST `generateContent` endpoint, key sent in the `x-goog-api-key` header (never in the URL). Use `gemini-3.1-flash-image` (Nano Banana 2). Model names change: look up the current one. Use `gemini-3.8-flash` (or the current small flash model) for cheap text and vision classification.
- Local state: `captures/` (git-ignored: photos, renders, `jobs.json`, `spend.json`), `public/closet/` (git-ignored: layers + `closet.json`), `public/looks/base.png` (git-ignored: the user's cutout).
- Dev-server middleware in `vite.config.js` provides the API (section 8). Endpoints: `preview`, `image`, `add`, `jobs`, `remove`, `restore`.
- Scripts: `scripts/generate.py` (calls Gemini), `scripts/extract_garments.py` (cutouts).
- **Do not commit the user's face, photos, renders or API key.** If the repo is public, assume everything personal is a leak.

## 4. Visual and UX rules (the user's design system)

- Light mode, white page, **Geist** font, one neutral accent (black), 4px spacing grid. Corner radii: 12px cards, 8px buttons, 6px inputs; nested elements smaller than their parent.
- No decorative gradients, no drop-shadow theatrics, no green anywhere in the UI, no colored left borders, no scrollbars shown (still scrollable).
- WCAG AA contrast, visible focus rings, 44px touch targets on mobile, honor `prefers-reduced-motion`.
- **Copy rule: before writing any UI text, ask whether this user already knows it or the screen already shows it. If so, delete it.** So: no "Drop to add to your closet" overlay text, no headings over the closet ("Top / Bottom / Shoes" over obvious thumbnails), no caption describing the base outfit, no tooltips explaining drag. Remaining text: item names under the model (linked to the product page when there is a real URL) and error messages. Keep screen-reader `aria-label`s.
- **Layout:** the model is a cutout (transparent PNG) centered on a pure white page, full height. A floating closet panel at the left: **one continuous 2-column grid of garment cutout thumbnails, filled top to bottom, no per-type gaps** (order hats, eyewear, tops, bottoms, shoes). On phones the closet is a floating, horizontally swipeable bar at the bottom. A small **debossed** wordmark (one SVG inner-shadow filter turning the logo into one pressed-in shape: flat fill slightly darker than the page, shadow inside the top edges, light on the lower rim) sits top-left.
- Hover (or focus) a closet card to reveal a small **×** to remove it (Delete key too). Removal moves the files to `captures/removed/` and shows an **Undo** for ~8 seconds at the top of the page. The original render is kept, so re-adding the same product costs nothing.
- Dropping a link/image shows a dashed frame while dragging over the page. While an item generates: after **1 second**, show a **grayscale dot-matrix shimmer** (tiny dots, a soft band of light sweeping across at a steady pace, riding on opacity not dot size, resting dots very faint, no accent colors) over the body region that will change, plus a shimmering placeholder card at the end of the closet grid. When done, dots fade out as the garment appears; nothing resizes.
- Compositing is done on a `<canvas>`: draw the cutout, then each worn layer in z-order. Layer boxes are stored as **fractions of the base image**, so they line up at any display size.

## 5. The base model (build this first; everything depends on it)

The base is **one fixed, never-regenerated photo**, because every saved layer is registered to its exact pixels. Settle it before generating clothes.

1. **Judge the body from the video/photos and measurements.** Do not try to hand-build a 3D mannequin (it looks low-poly and the user rejected it). A real-looking person is required.
2. **Generate the base with the image model** from: the selfie (face), a frame of the user (body), and a simple body-proportion guide. Prompt (adapt the numbers to the user):

> Re-photograph the woman in image 1 as a full-body fashion lookbook photo. Output a tall 9:16 image. BODY: keep her body exactly as in image 1: [height], [weight], [proportions in words], same skin tone. Outfit: [see below]. FACE: her face must look like the woman in the selfie in image 2: same eyes, eyebrows, nose, lips, face shape. Soft, relaxed expression with a subtle smile, natural makeup. HAIR: [length, part, style]; keep it swept BEHIND the shoulders so it never covers the neckline or chest and doesn't tangle with clothing layers. POSE (editorial but nothing crossing the torso or legs): standing facing the camera, body turned very slightly, weight on one leg so the hip pops, other knee slightly bent and that foot a short step forward; **one hand on the hip with the elbow out, the other arm hanging relaxed and away from the body; hands must NOT touch the thighs**; shoulders back, confident gaze. Legs apart and not crossed. SETTING: seamless pure white studio background, soft even light, full body head to toe with space above and below, sharp, photorealistic.

3. **Base outfit (important):** a **strapless, light sand-beige bandeau, slim (about half the height of a normal bandeau), plus plain black shorts and white ankle socks, barefoot is not used.** Why: a sports bra (straps) shows under halters and off-shoulder tops; a black bandeau still shows through sheer tops; a literal "nude/skin-matching" bandeau is **blocked by the safety filter**. Wording that passes: *"a light sand-beige color, slightly lighter than her skin so it is clearly visible as fabric, with a visible finished top and bottom edge."* Blocked attempts are not charged. White socks hide the foot-shape problems that bare feet cause under sneakers and flowing hems.
4. If you edit the base later (e.g. change the bandeau), **the model will drift ~1% in position**. Re-register the new image onto the previous frame by whole-figure alignment (ECC affine on grayscale, with the edited chest band masked out) and check the legs/feet changed <1%. If you skip this, every saved layer misaligns.
5. **Cut the base out:** `rembg` with `isnet-general-use` and alpha matting (`foreground_threshold=240, background_threshold=15, erode=6`). Save as the transparent PNG shown on the page. Keep the white-background version too; it is the input to every render.
6. Keep the base around 878×1792 (9:16-ish). Pick one size and never change it.

## 6. The garment pipeline (two Gemini renders per new item, plus a local cutout)

**Why two renders.** The user requires clothing layers that contain **no body parts at all** (no skin, hands, hair), because baked-in body parts show up wrongly on other bases and other outfits. Rendering the garment "on an invisible body" in one step fails: with no body to fit to, the model guesses the size and position (a halter came out huge with its neck-tie over the face). So:

- **Step 1: on-body render (for fit).** Input images, in order: (1) the base photo, (2) the product photo (plus extra product views when you have them, e.g. back of pants). Output: the user wearing the item.
- **Step 2: isolate.** Input: the step-1 render. Output: the same picture with everything except the garment turned solid green.
- **Step 3: local key.** Remove the green, recover soft edges and sheer areas, save a transparent PNG cropped to its bounding box, store its box as fractions.

Always call Gemini with the framing locked (section 7).

### 6.1 Step 1 prompt (assemble from these parts)

**KEEP (always first):**
> Image 1 is the person. Keep image 1 EXACTLY the same everywhere except that one garment: same face, hair, skin tone, her body's size and proportions (the garment keeps its own silhouette), same pose and arm position as image 1, same smile, same position in the frame, same camera, same plain white backdrop and lighting, and all her other clothing unchanged. Output an image with exactly the same size, framing and composition as image 1.

**Per slot (replace `{name}` with the product name):**

- **top:** *Replace only her light beige bandeau with the {name} shown in image 2 (if a model wears it there, copy only the garment, not the model). [SILHOUETTE] Reproduce it faithfully: same color, fabric, length, neckline, sleeves, prints and details. It sits naturally on her body; her arms stay exactly where they are.*
- **bottom:** *Replace only her black shorts with the {name} shown in image 2 (if a model wears it there, copy only the garment, not the model). [SILHOUETTE] Reproduce it faithfully: same color, wash, fabric, rise, length, pockets and details. Because she is only 5'2", long legs bunch or stack naturally at the bottom. Keep her white socks visible below if the hem is above them.* (Adjust "5'2"" to the user.)
- **shoes:** *Put the {name} shown in image 2 on her feet, worn over her white ankle socks, exactly where her feet are now. Reproduce them faithfully: same color, material, shape and details.*
- **hat:** *Put the {name} shown in image 2 on her head (if a person wears it there, copy only the hat). Cool, editorial vibe: she wears it low on her head, pulled down so the brim or front edge shades and partly covers her eyes, at a realistic size for her head; her hair falls naturally out from under it at the sides and back, keeping its length and color. Reproduce the hat's shape, brim, crown, material, color, stitching and any logo exactly. Keep her smile, mouth and the rest of her face below the eyes unchanged.*
- **eyewear:** *Put the {name} shown in image 2 on her face (if a person wears them there, copy only the eyewear). Cool, editorial vibe: they sit naturally on her nose and over her ears, sized correctly for her face, and the dark lenses fully cover her eyes so her eyes are not visible. Reproduce the frame shape, thickness, color, finish, lens tint and any logo exactly. Keep her smile, mouth, hair and the rest of her face unchanged.*

**[SILHOUETTE] (tops and bottoms), the general rule:**
> SILHOUETTE MATTERS MOST: the garment keeps its own designed cut and volume exactly as in image 2, not shrunk to her body. If it is wide-leg, flared, bootcut, balloon, barrel, parachute, baggy, oversized, boxy, A-line, puffed or draped, keep the full width and fullness, with fabric standing away from her body and pooling or flaring at the hem the way it does in image 2; if it is slim, fitted or bodycon, keep it close to her body. Match the proportions of image 2 (how wide it is relative to the wearer, where it flares or balloons, its length), scaled to her [height] frame.

**Plus a per-item silhouette description** (this is what actually fixed wide/balloon pants rendering too slim; the general rule alone barely changed the result). Before rendering a top or bottom, send the product photo to the small vision model with this prompt and append the answer to the step-1 prompt as *"This item's exact silhouette (from the product photo), reproduce it faithfully on her: …"*:

> The product is "{name}". Describe ONLY its silhouette as worn in this photo, in 2-3 plain sentences a fashion illustrator could follow: fit category (e.g. skinny, straight, wide-leg, flared, balloon, barrel, oversized, cropped, boxy, A-line, bodycon), how wide it is compared with the wearer's body at key points (e.g. "at the hem about 2.5x the width of the ankle", "sleeves twice the arm width"), where it gains volume, flares or drapes, where it sits (rise/waist, length, whether the hem pools on the floor or covers the feet), and how the fabric hangs. No colors or brand.

(Give that call a generous `maxOutputTokens`, e.g. 4000: thinking models spend tokens before answering and return nothing otherwise.)

**MATERIAL (always appended):**
> [If the shop lists it: "The shop lists the material as: {material}. "] Make the fabric behave like that material as seen in image 2: its weight and thickness, stiffness or drape, stretch, sheen or matte finish, and surface texture (for example rigid denim holds structured folds, rib knit hugs the body, satin catches light, fleece looks soft and thick).

End with: *Realistic fabric folds. Photorealistic.*

**Reading material:** parse it from the product page's public text or `"material"` schema data (labels like "Composition", "Material", "Fabric", percentage blends such as "95% Polyester, 5% Elastane"). Many sites load composition after the page opens and leave nothing to read; do not scrape private APIs or impersonate a browser to get it. The photo-based fabric guidance covers that case.

### 6.2 Step 2 prompt (isolate), exactly

> Image 1 shows a person wearing a {WHAT}: the {name}.
>
> DO NOT ZOOM, CROP, REFRAME OR RESIZE: the output must be the same full-length shot as image 1, at the same scale, with the camera exactly where it is; the item stays at exactly the same pixel position and size as in image 1, with the same empty space around it.
>
> Edit image 1: keep ONLY that {WHAT} exactly as it is, with the same position, size, outline, folds, colors, prints and details, perfectly aligned to image 1. Replace EVERYTHING else with flat, solid, pure green (#00FF00): her skin, face, hair, neck, hands, arms, legs and feet, all of her other clothing, and the background. Where her body showed through openings of the item (neckline, armholes, sleeves, waistband, leg openings), fill with green or the inside of the garment. SHEER FABRIC: wherever the item is sheer, mesh, lace, chiffon, tulle or otherwise see-through, do NOT put green behind it; keep the skin showing through the fabric as in image 1 (natural skin tone, it does not need to match exactly), so the sheer parts look like the fabric worn over skin. Green goes only outside the item's outline. Do not redraw, move, resize, straighten or restyle the item. No shadows or gradients in the green. Output exactly the same size and framing as image 1.

`{WHAT}` = "top / upper-body garment", "bottoms", "pair of shoes", "hat", "eyewear".

(The explicit no-zoom line exists because step 2 sometimes redraws the garment ~2× too big. Fixing that with image-alignment code made things worse; telling the model not to zoom is what worked. If one item still comes out wrong, re-render just that item.)

### 6.3 The local key (Step 3), `extract_garments.py --ghost`

- **Opacity is proportional to the remaining green excess.** `green = clip(G − max(R, B), 0, 255)`; `opacity = clip(((1 − green/255) − 0.10) / 0.82, 0, 1)`. A hard threshold (the first version) deletes sheer black mesh entirely, because mesh over green looks "fairly green".
- **Un-mix edges:** for partly covered pixels, `garment = (pixel − (1 − a)·green) / max(a, 0.08)`. This recovers thin white ties and lace as their real color instead of light green.
- **Despill:** clamp green to `(R+B)/2 + 4`, **except** when the solid area of the garment is itself green (median `G − (R+B)/2 > 6`: olive, moss, sage). Then only clean the soft edges, otherwise the garment is tinted brown. Bright neon/kelly greens cannot be keyed from a green background: use a magenta background for those items.
- **Recolor an edge ring** from nearby interior colors, erode the alpha one pixel and blur 3×3, to remove outlines and green fringe.
- Drop connected components under ~150 px (specks), keep real parts (two shoes, both lenses), crop to the bounding box, store `box = [x, y, w, h]` as fractions of the base image, and set `z` by slot. No "erase" masks are needed for body-free layers.
- Test the key offline first: paste a known layer on green, key it, check there are zero green-ish opaque pixels.

### 6.4 Cutting from on-body renders, for items without a green step (the user's first version)

Only needed if you drop the second render. Align the render to the base by the head (ECC), segment clothes with `rembg` `u2net_cloth_seg` and the person with `u2net_human_seg`, then cut the layer from the render. This works but leaves slivers of skin, hand edges and the wrong silhouette at leg gaps; each fix (cover patches that erase base body where a garment moved a limb; taking person pixels inside pants' bounds to keep side piping; erasing base body showing through leg gaps) added complexity. The two-step green pipeline replaced all of it.

## 7. Calling Gemini correctly (the failure modes are all here)

- **Lock the framing.** Gemini picks its own aspect ratio and crop. Pad image 1 with its own background color to the nearest supported ratio (e.g. 9:16), request that exact `aspectRatio`, then **crop the result back** to the original area. Verify the output size equals the base size; a render that comes back 944×1133 means unusable framing.
- Send images as base64 `inline_data`; request `responseModalities: ["IMAGE"]` with `imageConfig: {aspectRatio, imageSize: "1K"}`. 1K is enough (the base is only ~878×1792).
- **Safety filter:** blocked requests return `IMAGE_SAFETY` and are not charged. Rephrase (see the bandeau note in section 5).
- Run independent renders in parallel if you like, but **write the spend log under a file lock**: two writers once dropped an entry.
- **Cost control:** at 1K a render is ~$0.07; a two-step item is ~$0.14. Log every successful render (`date, job, resolution, usd`) and refuse to start a run that would pass a monthly cap (default $5). Show the user the running total.
- **Never regenerate what exists.** Every step checks whether its output file already exists and skips if so. This is what makes retries and restarts free.

## 8. Jobs: adding an item must never be lost

The first version ran the whole thing inside one HTTP request; a page reload cut it off after the user had already paid for the render, and the item vanished. The fix:

1. `POST /api/garment/add` **writes a job record to `captures/jobs.json` and returns immediately** (`202`). The work runs independently of the page: download product photo → (silhouette description) → step 1 → step 2 → key → write `closet.json` → mark `done`.
2. Each step is idempotent (skips if its output exists); on dev-server start, **resume unfinished jobs**.
3. `GET /api/garment/jobs` returns unfinished and recently finished jobs. The page polls every 2 seconds, restores pending/failed jobs on load, wears each item as it finishes, and shows failed ones as dashed cards that retry on click.
4. **Browsers throttle timers in background tabs** (common in split-screen). A job can finish and drop off the "recent" list before the page polls again. So: if a job the page is tracking is no longer listed, treat it as finished and reload `closet.json`; also check immediately on `visibilitychange`.
5. Re-adding a finished or failed job resets it to `queued`; **never delete an existing render** when re-adding.
6. Item **IDs must be unique per product**: `shop-<productNumber>-<slot>` when the link has a number, else a hash of the full path. (An early version used a truncated path, so every product from one shop got the same ID and new items were treated as already owned.) "Already in the closet" = same link, or the exact same ID.

## 9. Getting items in

- **Product link:** the server fetches the page and reads `og:title`, `og:image` (use the larger image variant if the shop offers one), and any listed material. If the name carries no type word, a tiny vision call on the product photo picks the slot. Slot keywords (extend them): sunglasses/glasses/eyewear → eyewear; hat/cap/beanie/bucket/beret… → hat; sneakers/shoes/boots… → shoes; jeans/pants/skirt/shorts/joggers… → bottom; everything else → top. **Name-only guessing failed on a product called "ARGON C1 BLACK" (sunglasses), the render changed nothing, and a fake "top" was saved.** Always fall back to looking at the photo.
- **Unreadable page:** show "Couldn't read that page. Drop or paste a screenshot instead."
- **Screenshot or image file** (dropped, pasted with ⌘V, or a bare image URL): save it, send it to the vision model to get `{slot, name, material}` as JSON, then run the same job. Fingerprint by file hash so the same image is recognized next time. Tell the user to crop screenshots to the single item.
- Remote product photos can come from a CDN that wants a referer; send `Referer` = the product page.

## 10. Hard-won rules (each one cost a debugging round)

1. **Fix the base first, then the closet.** Layers are only valid for the exact base they were cut on. Changing pose or hair means re-rendering every item. A base edit that changes *only* the clothing (bandeau) keeps layers valid if you re-register the frame.
2. **Hands off thighs, hair behind the shoulders, white socks, simple base outfit**: these were all done to make future renders and cutouts easier.
3. **Render each item alone.** A garment cut from an outfit render is missing whatever other clothing hid it (shoe tops under cuffs).
4. **Pants layer over shoes, tops over pants**; pant cuffs must be able to cover sneakers, so bottoms keep their full length and shoes sit lower in z-order.
5. **Silhouette fidelity needs a per-item description**, not just a general rule (section 6.1). Wide-leg, flared, balloon and draped cuts otherwise get pulled in to the body.
6. **Do not fix a model-side problem with image-processing code.** Zoomed step-2 outputs were "fixed" with alignment/warping code that broke other items and re-cut the whole closet several times while the user watched. One sentence in the prompt fixed it. Test any cutter change on **one item**, never loop it across the closet.
7. **Don't stack "helpful" UI text.** See the copy rule in section 4.
8. **Slow "generation" states need design:** under 1 second show nothing; over 1 second show the dot-matrix shimmer.
9. **Token/cost anxiety is real.** Be able to answer "what did we spend and why" from the spend log, and keep local re-cutting (free) separate from model renders (paid).
10. **Model names retire** (e.g. `gemini-2.5-flash` stopped working for new keys). When a call 404s, look up the current name instead of guessing; a silent fallback to "top" hid this once.

## 11. Order of work

1. Collect inputs (section 2); set up `.env` with the user (they edit it themselves).
2. Base model: generate, tune pose/hair/outfit, cut out, freeze (section 5).
3. Page: canvas compositor, closet grid, drag/drop/click, remove + undo, logo.
4. Garment pipeline for one item end to end (section 6), test the key offline, then add the job system (section 8).
5. Link/screenshot ingestion (section 9), slots for hat/eyewear.
6. Spend log and cap; README documenting how to re-run steps and what is git-ignored.
7. Only then add more items. Show the user each new item before moving on.

## 12. Things to say to the user

- Keys: "put it in `.env` yourself; don't paste it here."
- First paid action: show the per-item cost (~$0.14) and the monthly cap.
- If an item comes out wrong: ask which one, redo only that one, and report the cost.
