# Writing Guide

How to write documents, code comments, issues, pull requests, commit messages and replies, in the workspace and in the projects worked on from it. The guidelines are adapted from documentation and commenting guidelines proposed by Val Schmidt (https://github.com/valschmidt).

## Which rules apply

For text written to the user (replies, questions, reports), the user's own preferences come first. They cover how agents write to that user, and anything the user wants stricter than this guide. They live in the user's own instruction files for each tool, outside this repository. In a project that has its own style, that style comes first. Otherwise this guide applies.

This guide applies to new and existing text. Updating existing text is separate work: a change does not have to rewrite text it does not otherwise touch. No hook checks it. In a Standard or Deep review, the `review-code` skill reads the new or edited text against it (see the consequences map in `principles_review_guide.md`).

## Plain prose

A slogan is easy to approve and hard to check, and text approved in that style has turned out not to say what its owner meant. The points below keep a statement checkable.

- Use a heading that names the topic, such as "Losing data". A slogan such as "Don't lose what can't be rebuilt" does not say what the section covers.
- Write complete sentences. Strings of fragments joined by commas, colons and semicolons are hard to read, and one dense sentence is usually clearer as two plain sentences and an example.
- Say which program or person does what, and when. Do not write that a program or a file "says" or "knows" something when that hides which program does the work.
- Use "must" and "must not", and state the exceptions. Use "always" and "never" only for a rule that has no exception.
- State what is true instead of a balanced contrast such as "an inconvenience, not a loss".
- Keep bold for words that need it. A bold lead phrase on every bullet makes a list harder to scan.
- Be concise. Divide a long document into sections or pages.
- Start a reply with the answer or the action, and give the reasoning after it.

Before and after, from a design document:

> Before: **Don't lose what can't be rebuilt.** The records about sources are never lost. A tile is never thrown away or written over unless it can be rebuilt from recordings that can be reached.

> After: **Losing data.** Most of the store is built from recordings, so a lost or damaged tile can usually be rebuilt. A few things can't be rebuilt and need protecting: corrections, exclusions, tags and footprints, which are written by people or tools and aren't kept anywhere else; tiles on a machine that can't reach the recordings they came from; and data a builder holds in memory that hasn't been written to disk yet. The store's tools must not delete or overwrite any of these.

## User and developer documentation

**User documentation** is for people who use the software. Describe what it does now and how to use it. Leave out how it was developed: bugs that were fixed, earlier versions, and issue and pull request numbers.

**Developer documentation** is for people who change the software. It includes code comments and design documents. Explain why something is done the way it is. Cite an issue, a pull request or a decision record where it helps, but give the reason in the text too, so the reader doesn't have to look it up.

If a file serves both, put each in its own section, with the user section first.

A script header serves both. The part a script prints as help text follows the user rule, and the rest follows the developer rule (see `script_header_convention.md`).

## Code and comments

- A comment explains why the code does what it does, and the parts a newcomer would find hard. The aim is not more comments overall.
- A variable name describes what the variable holds, or a comment defines it.
- Cite a paper or an algorithm where it is implemented and in the documentation, with equation numbers where possible. Open the source before citing it (see "Verify Before Claiming" in `AGENTS.md`). Say when a cited source is a preprint.
- When general code was first built around one case, the documentation presents that case as an example, not as the purpose.
- A bug fixed in another project's library is not documented as part of this project. A workaround that remains in this project's code gets a short comment saying why it is there, so that nobody removes it by mistake.
- A routine configuration change gets no comment, or one line. The reason goes in the commit message.

## Issues, pull requests and reports

- An issue, a pull request or a report starts with what the work is, for a reader who has no context.
- Each issue or pull request number comes with a few words saying what it is, and whether it is open, closed or, for a pull request, merged.
- Pull request titles and summaries say what kind of change it is: new code, reuse of something existing, or configuration only.
- A problem report gives the symptom, the cause and the evidence. Proposed fixes go in a separate part.
- Describe how another project works without judging it. Report bugs plainly, with evidence.
- An image's aspect ratio is never changed.
