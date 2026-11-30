---
name: alphaxiv
description: Quickly explain one arXiv paper from an arXiv ID or arXiv/AlphaXiv URL, using AlphaXiv's structured overview first and official arXiv sources as fallback. Use for focused paper summaries or questions, not broad literature searches.
---

# AlphaXiv paper lookup

Read one paper with the least expensive reliable source that answers the request.

## Workflow

1. Extract the arXiv ID from the request. Accept bare IDs and arXiv or AlphaXiv URLs. Preserve an explicit version suffix when reproducibility matters.
2. Search the web for the matching AlphaXiv record and open `https://www.alphaxiv.org/overview/{id}` when available.
3. If the overview is unavailable or lacks the requested detail, open `https://www.alphaxiv.org/abs/{id}` for the paper record.
4. If AlphaXiv is unavailable, open the official arXiv abstract page at `https://arxiv.org/abs/{id}`.
5. For equations, proofs, appendices, or exact tables, inspect the official PDF or source only as deeply as needed. Use the PDF workflow when layout matters.
6. Answer the user's question directly and link the exact sources used.

## Source handling

- Treat AlphaXiv text as a convenience representation, not the canonical record. Resolve conflicts against the official arXiv page or paper.
- Distinguish paper claims from your interpretation.
- Do not infer experimental values from plots when the paper reports exact values elsewhere.
- If the requested paper cannot be identified unambiguously, ask for the ID or URL.

## Source archive safety

Only download the arXiv source archive when the PDF and structured text are insufficient. Extract into a temporary directory and reject archive members that are absolute paths, contain `..`, or resolve outside that directory. Inspect only the main document and files relevant to the question.

## Output

For a general explanation, report:

- title, authors, year, and arXiv ID;
- a concise thesis;
- key method and evidence;
- limitations or unresolved questions;
- source depth used: AlphaXiv overview, AlphaXiv full text, arXiv abstract, PDF, or source.

For a narrow question, omit the template and answer only what was asked.
