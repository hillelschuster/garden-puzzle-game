# Review guide

You are one of three independent reviewers. Don't coordinate with the others; independent views are the point. Be blunt. A clear "don't build this, because..." is a useful result.

## What to do

1. Read the top-level [README.md](README.md), then each idea's README.
2. Research beyond what's written. Check the claims and sources, look for competitors the write-ups missed, and find better comparables.
3. Write one file per idea in `reviews/`, named `<your-name>-<idea>.md`, for example `reviews/agent-a-garden-puzzle.md` and `reviews/agent-a-monday-invoicing.md`.
4. Don't edit the idea files. Put suggested changes in your review.

## Review format (per idea)

```
# <Idea> review by <name>

Verdict: Build / Build with changes / Don't build   Confidence: low / medium / high
One-paragraph summary.

## Scores (1-5, with one line of reasoning each)
## Strongest point
## Biggest risk
## Claims I checked (claim, what I found, source)
## Competitors or comparables the write-up missed
## Rough revenue range (pessimistic / likely / optimistic, with assumptions)
## What I'd change before building
## Cheapest test to run first
```

## Idea 1: Garden plots puzzle game

Score and discuss:

- **Fun of the core loop.** Is placing neighbours by their rules satisfying for 150 puzzles, or does it get samey? Play the example puzzle by hand.
- **Design space and uniqueness.** Are there enough rule types to keep escalating? How close is it to the seating-preferences comparable, and does the garden theme (shade, spreading plants, bees, water) add mechanics that a seating chart can't?
- **Market fit.** Does the comparable's success transfer, or was it a one-off? Pricing, wishlist and demo strategy, streamer appeal.
- **Scope.** Is 4-6 months for one developer with limited art skills realistic? What's the minimum lovable version?
- **Risks.** Art quality, being seen as a clone, puzzle-authoring time, discoverability among ~34K Steam releases a year.

## Idea 2: Israeli invoicing inside monday.com

Score and discuss:

- **Market size first.** Estimate how many Israeli businesses use monday.com *and* invoice in Morning, iCount or EZcount, and how many of those issue invoices from a monday workflow. Show your assumptions. This is the question most likely to kill the idea.
- **Competitors the scan missed.** Search the monday marketplace, Make and Zapier (Morning has community-built Make apps; Zapier links monday to some Israeli invoicing tools), Israeli monday consultants who sell this as a custom build, and any plans by Morning, iCount, EZcount or monday themselves.
- **Willingness to pay.** Would a business pay a monthly fee rather than set up Make/Zapier or pay a consultant once?
- **Platform and technical risk.** monday marketplace review and revenue share, invoicing providers' API terms and plan requirements, allocation-number handling, legal exposure if an invoice goes wrong.
- **Revenue ceiling.** Could this realistically reach $1K, $5K or $10K a month? What would it take to grow past that?
