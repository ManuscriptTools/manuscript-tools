## MODIFIED Requirements

### Requirement: Every idea states one point

Every idea line SHALL be followed immediately by one point line. The point SHALL be one proposition, or the question of an idea that raises one, that the positions of the idea support, limit or yield, and SHALL add no claim, number, condition or citation that the positions lack. It SHALL give the core claim of the idea in about one line, and use no term that no line before it has introduced. An idea that raises a question which its own positions do not answer MAY have that one question as its point, and an idea that only defines something SHALL have the statement that defines its main object, with the term that it defines. When an idea seems to hold two claims, its point SHALL be narrowed to the core claim, the other claims staying in the positions and one that stands beside the core claim being named in `DECISIONS.md` with the reason; it is a candidate to split only when later ideas use each of the two by itself. `flow:flow-draft` SHALL list the candidates with both claims, and no skill SHALL split an idea without the author's word. An idea that has a function and no proposition SHALL write `> point: — (function: road map)` or `> point: — (function: data availability)`; these two functions are the only exceptions, and each is written exactly so. A point line whose text begins with an em dash, or, spaces and dashes at its beginning aside, with `(function:`, is a function point; one that is not one of the two SHALL be reported as a format problem. A point that holds the word `function` elsewhere is a proposition.

#### Scenario: An idea without a point is a format problem

- **WHEN** an idea line is followed by a position line
- **THEN** a skill that checks the format of the file reports the idea as having no point

##### Example: the line after an idea line

| Line after `## K3 Why the timetable changed` | Result |
| -------------------------------------------- | ------ |
| `> point: The timetable changed because the second ferry was withdrawn.` | no problem |
| `- K3.1 \| question \| Why did the timetable change?` | the idea has no point |
| a blank line, then the point line | the idea has no point: the point line is the line immediately after |

#### Scenario: A function idea uses one of the two forms

- **WHEN** an idea only tells the reader the order of the sections
- **THEN** its point line is `> point: — (function: road map)`

#### Scenario: Another function is a format problem

- **WHEN** a point line reads `> point: — (function: summary)`
- **THEN** a skill or a command that checks the format of the file reports the line as a format problem

#### Scenario: An idea that holds two claims

- **WHEN** one idea says that the second ferry was withdrawn and that the new timetable has fewer crossings, and a later section uses each of the two by itself
- **THEN** `flow:flow-draft` writes one of the two as the point, lists the idea with both as a candidate to split, and splits it only when the author says so

##### Example: what is done with two claims

| The two claims of an idea | What is done |
| ------------------------- | ------------ |
| "the second ferry was withdrawn" and "the new timetable has fewer crossings"; Section 4 uses the first and Section 5 the second | a candidate to split: later ideas use each by itself |
| "two crossings are the most one ferry can run" and "a crossing takes four hours", which only the first uses | one idea: the second supports the first, and the point is the first |
| a result and the method of its proof, in an appendix | one idea: the point is the result |
| two claims that later ideas do not use, or of which they use one | one idea: the point is narrowed to the core claim |
