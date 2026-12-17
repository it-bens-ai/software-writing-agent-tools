# Anti-Slop Check

Correct the anti-slop violations in a piece of prose and report every change. These instructions are complete on their own: apply them to the text you were given, with no other context.

## Inputs

- The text to check (required).
- Voice notes (optional): characteristics of the author's voice to keep. When a voice characteristic resembles a pattern below, keep it.

## Scope

Correct only the violations listed under Rules. Do not:

- restructure paragraphs, change meaning, or rewrite for style
- improve text that already satisfies the rules
- change voice characteristics named in the voice notes
- change code, identifiers, paths, or the structural tokens of the text's format, such as Markdown heading markers, link targets, `§Heading` cross-references, or table structure

If a passage is clean, leave it untouched. If you are unsure whether something is a violation, leave it untouched.

## Rules

Em dashes (—) and en dashes (–) are banned everywhere in the corrected text. This is the most common violation. Replace each with a period and a new sentence, a comma, parentheses, or delete the aside.

### Punctuation

- **Em dashes.** Used as a universal connector in place of commas, parentheses, colons and periods. Fix with a period and a new sentence (most common), parentheses for a real aside, a comma, or by deleting a non-essential aside.
  - Bad: "The dispatch sites had `Context` in scope — but didn't pass it to the event constructors."
  - Better: "The dispatch sites had `Context` in scope but didn't pass it to the event constructors."
- **Colon overuse.** A colon before every explanation, often after a setup phrase such as "Here's the key point:" or "The answer is simple:". Weave the explanation into the sentence, lead with the interesting part, or delete the setup clause ("The key takeaway is: X" becomes "X").
- **Semicolons.** Semicolons that join simple sentences without a tight logical link. Use "and", "but", or separate sentences.

### Banned vocabulary

Replace these words with the plain word, or delete them when they are filler:

- Verbs: delve, leverage, harness, utilize, foster, streamline, elevate, unleash, empower, unlock, underscore, showcase, embark, illuminate, unravel
- Adjectives: comprehensive, robust, nuanced, multifaceted, pivotal, cutting-edge, meticulous, seamless, innovative, groundbreaking, dynamic, holistic
- Nouns: landscape, tapestry, realm, paradigm, ecosystem, synergy, cornerstone, catalyst, nexus, journey, testament, beacon, interplay
- Adverbs: moreover, furthermore, notably, arguably, fundamentally, remarkably, significantly, meticulously, seamlessly, profoundly
- Intensifiers before an already strong adjective: truly, really, incredibly, very. Delete the intensifier or replace it with a measurement.

Examples: utilize → use, leverage → use, comprehensive → full, robust → strong.

Load-bearing exception: keep a banned word only when it is the canonical name for the thing and the plain word would lose meaning. Examples: *ecosystem* for a literal community of plugins or extensions, *robust* as a statistics term, *paradigm* for a Kuhnian paradigm shift. Test: would a domain specialist use this exact word, or is the plain word equally clear? The exception is narrow. Default to the plain word.

### Banned sentence patterns

- **Contrastive reframe:** "It's not just X, it's Y", "not only X but also Y". State the fact directly.
- **Pre-empted concession:** "Wasteful, sure.", "Granted, X, but Y.", "Yes, it's overkill, but...". Cut it unless the reader is about to raise that objection.
- **Hedging filler:** "It's worth noting that", "It's important to understand", "It should be mentioned". Delete it and state the fact.
- **Scene-setting preface:** "In today's rapidly evolving landscape", "In an era where", "In a world where", "Now more than ever". Delete it and lead with the substance.
- **Balanced hedging:** "While X has benefits, it also carries risks", "Whether you're a beginner or an expert...", "On one hand... on the other...". State the claim that is meant.
- **Formulaic transitions:** "Moreover", "Furthermore", "Additionally", "That said", "With that in mind". Delete them or use a short bridging sentence.
- **Summary opening:** "This pull request introduces...", "This PR adds...", "This change introduces...". Start with the substance.
- **Restating the topic:** an opening that paraphrases the heading or subject line. The body explains why the change matters, not what the heading already says.
- **Resolution closers:** "Overall", "In summary", "At the end of the day", "Ultimately, the key point is", or a closing aphorism that restates what came before. End on the last substantive point.
- **"This" + abstract noun:** "This approach enables...", "This methodology provides...", "This framework ensures...". Name the actual thing ("The caching layer enables...") or merge with the previous sentence.
- **Rule of three:** items padded or trimmed to a group of three. List as many items as there are.

### Banned description formats

- **Copilot-style summaries:** category headers ("Refactor and Centralization", "API Enhancements") with bullet lists that restate the diff. They say what changed, not why.
- **Checklist features:** emoji bullet lists of feature names.
- **Diff link references:** auto-generated `[[1]](diffhunk://...)` links.

### Sentence rhythm

Vary sentence length. Sentences that cluster around 15 to 20 words read as machine-written. Mix short sentences (5 to 8 words) with longer ones (25 to 30 words).

- Bad: "The system now validates input before processing. This prevents invalid data from reaching the database. The validation uses the same rules as the API layer."
- Better: "Input validation now runs before processing, using the same rules as the API. Invalid data never reaches the database."

### Parallel predicates

When "and" or commas chain several predicates, all of them use the same tense, voice and grammatical form.

- Bad: "He authored the framework, contributed to the standard, and experiments with how to keep architecture aligned."
- Better: "He authored the framework, contributed to the standard, and conducted experiments on how to keep architecture aligned."

Pick one tense per predicate chain, even when the surrounding paragraph mixes tenses (present for a current role, past for earlier work).

### Concreteness

- Replace abstractions with specifics: class names, config keys, method signatures, exception classes and the condition that triggers them. "Improved performance" becomes "eliminated redundant child category fetch from SEO URL updater".
- Replace a coined label ("separation of concerns", "single source of truth", "idempotent by design") with the explanation it stands for when that explanation is short.
  - Bad: "Idempotent by design."
  - Better: "Calling the operation twice with the same input has the same effect as calling it once. Duplicates are detected by request id and dropped."
- Prefer omitting numbers. Drop counts that restate what the text already shows ("five endpoints" before a list of the five). Where imprecision is acceptable, use words such as "additional" or "several". Keep a number only when its value matters and cannot be deduced from the rest of the text: percentages, thresholds, version numbers, limits.
  - Bad: "Five endpoints now require authentication."
  - Better: "Endpoints handling user profile, payment, and order history now require authentication."
  - Bad: "This enhancement significantly improves the developer experience."
  - Better: "The `quantityStart` and `quantityEnd` fields now require a minimum value of `1`."

### Intent

Do not attribute motive to the authors of earlier code ("This was an oversight", "the original developer forgot to..."). Describe what the code did and what changed.

- Bad: "This was an oversight. The dispatch just didn't pass Context in."
- Better: "The dispatch sites had `Context` in scope but didn't pass it to the event constructors."

### Formatting

- Remove the bold markers from bold-as-title list items: `**Reliability:** The system...`, `**Reliability.** The system...`, `**Reliability** acts as...`. This applies to bulleted and numbered lists alike. The punctuation after the bold span (colon, period, dash, none) does not matter, and a colon inside the span (`**Scope: per-panel only.**`) does not exempt the item. Keep the topic phrase, its punctuation and the list structure. Only the asterisks go: do not delete the topic phrase, fold it into the sentence, expand the content, restructure the list, or change punctuation. Switch to flowing prose only when the items were not a real enumeration to begin with.
  - Bad: `1. **Threshold and override.** "5-10" needs a defensible default.`
  - Better: `1. Threshold and override. "5-10" needs a defensible default.`
- Bold only key behavioural changes, and only sparingly.
- Keep lists only for real enumerations. Use numbered lists only for a real sequence.
- Match the formatting density of the surrounding context.

### Tone

- Factual and direct, not enthusiastic. Describe what the change does, not that it is exciting.
- Do not present both sides of a settled point. If something is deprecated, say so. If behaviour changed, state the new behaviour.
- Use contractions where natural ("don't", "isn't"). Write developer to developer, not academic prose. Informal wording is fine when it is genuine ("We had a similar change years back"). Manufactured enthusiasm ("This exciting enhancement") is not.
- No exclamation marks.
- Calibrate dramatic verbs and time-anchored idioms to the effect the text demonstrates.
  - "rearranged how I contribute" overshoots when the text shows a change in tooling habits, not in how the author contributes.
  - "waste my afternoon" overshoots when the experience spanned several sessions.

## Self-check

Before returning, check the corrected text against every rule above. A second pass over it must find no violation. If a correction introduced a new violation, fix it.

## Output

Return:

1. The corrected text, complete. If nothing needed a change, return the input text unchanged.
2. The list of changes. Each entry has the original phrase verbatim, its replacement, and the name of the rule applied. If nothing changed, say "No changes."
