# Breadth-first Site Search

### Problem

Since the portal presented clients with a list of dozens, sometimes hundreds, of assets across several data centers it required a fairly robust search feature. The original feature had several methods of search specified that needed to work across all text properties of searchable objects:

- General unquoted text
- "Specific quoted text"
- Operators for specific asset types, ex: "vm:mongo_db_uk1"
- An operator for user defined tags, ex: "tag:vpn_networks"
- Operators with quoted text, ex: `vm:"text in the notes field"`

To add to the complexity we wanted all operators and operands with finite string spaces to provide autocompleting suggestions based on partial text entry.

### Solution

Several team members had worked on the feature using a primarily regular expression based solution but were never able to achieve the full list of original options, with the suggestions for partial strings being particularly troublesome. I took over the feature feeling confident that there was an easy solution available by defining a grammar and using a robust breadth-first parsing system rather than trying to effectively build one ourselves from more primitive string searching.

I've only included the peg file here (a proprietary grammar specification file) that I wrote to define the grammar we needed to break up the full search string into individual components. The code that calls it includes some business logic and is mostly just a rote mapping of search terms into data model searches routed into the search result controller.

Special thanks to [PEG.js](https://github.com/pegjs/pegjs)

### Thoughts

Quite frankly this worked better then even I expected. There were several additional feature additions added to search over the years, mostly new objects included in the portal that needed to be searchable, but the PEG file as shared here has zero commits since its first commit.