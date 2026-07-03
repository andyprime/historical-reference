# Performant Table Component

### Problem

Early in the creation of the portal we built a simple reusable component for tables with built-in paging and filtering since most pages describing a virtual datacenter are displaying data in tabular format. However since it was written so early in our experience with the framework there were a number of bad design choices that would eventually come to bite us. Notably the original version would instantiate and maintain DOM elements for every object passed into the table as a row, regardless of whether it was being displayed or not. This flaw went largely undetected until the team managing the Active Directory backing our administrative pages imported around ten thousand historic records and the user management pages became completely non-functional.

### Solution

The solution here was obvious, the component needed a deep rewrite that could be subbed into existing table instances without requiring extensive rewrites. It only needed immediate replacement on pages where there were production cases of datasets large enough to cause the performance problem but given the importance of the administrative user pages getting a pull request approved quickly was a high priority.

The required feature set for our table widget was:
- Pagination, with only displayed rows existing in-DOM
- Filtering, blanket search across all cell text
- Session persist of filter searches
- Standard and custom row and cell definitions
- Custom cell definitions to specify different strings for display, search and sorting
- CSV export, with cell definitions for csv-safe cell content
- A separate version for tables backed entirely via remote API data

I've included the files for the two main table types and the row base class as a reference, the smaller sub-controllers like the filter and pagination widgets don't add much of interest. 

Some of the complex uses of the table get pretty complicated but here is a basic example to demonstrate how it comes together:

```
    @overrideTable = new BigPhilController
        rowController: RedactedRowController
        title: 'Redacted'
        id: 'redacted'
        hideFilter: true
        hideExport: true
        fields: [
            label: 'Name'
            name: 'name'
            flatValueFn: (item) -> item.item.name?.toLowerCase()
          ,
            label: 'Members'
            name: 'members'
            cellValueFn: (item) -> item.item.members.length
          ,
            label: 'Status',
            name: 'status'
            cellValueFn: (item) -> if item.item.isValid() then 'Current' else 'Closed'
          ,
            label: ''
            name: 'delete'
            sortable: false
        ]
        sort: [
            field: 'name'
        ]

```

(The name Big Phil is just a team in-joke after calling the predecessor "filter" so many times)


### Thoughts

To some extent all front end table components will never fully satisfy every use case or developer, and the MVC style of the framework forces a certain heavy structure onto rows and cells, but this project was largely successful from the standpoint of providing a well functional tool that operated close enough to its predecessor, especially in an expedited time frame to fix the administrative pages.