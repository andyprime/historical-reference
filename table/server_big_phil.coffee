define [
  'app/controllers/filter_table/big_phil'
  'app/controllers/filter_table/big_phil_item'
  'app/controllers/filter_table/advanced_filter'
], (
  BigPhilTable
  BigPhilItem
  AdvancedFilterController
) ->
  class BigPhilServer extends BigPhilTable
    ###
    Extends FilterTable to do server-side paging and sorting.

    Call `initialize()` after an initial render to fetch the first set of rows. There is no need to ever
    call setItems.

    <h4>Configuration</h4>

    Options to the constructor are the same, with the addition of:

    `fetchFn' is a function called whenever the table needs to display new data. It is expected to take
    the table settings and massage them into whatever format the end point requires.

    fetchFn will be provided the following parameters:
      - pageSize; number of records per page (this might be a formality if the server dictates this in practice)
      - page; the page to request from the server, this value will start at 0 for the first page, massage as needed
      - sortArray; the internal sort array, normally an array with a single property and sort order
      - filter; the internal filter object, exact specification up to the relevant filter controller

    fetchFn is expected to return a promise resolved with the following data construct:
      - page; the page returned by the server, not currently used, but a handy sanity check
      - total; the total number of possible records
      - records; the records for the reported page, obviously there should never be more than pageSize

    <h5>Field Definition</h5>

    `serverName` is the name of a given column server-side, which might be handy if you have given the columns a different name locally.

    ###
    allowMultiSort: false
    hideExport: true
    fetching: false

    constructor: ->
      super
      # Init server side filter
      unless @hideServerSideFilter

        advancedFilters = []
        for field in @fields
          if field.advancedFilter?
            advancedFilters.push
              'label': field.advancedFilter.label or field.label
              'controller': field.advancedFilter.controller
              'params': field.advancedFilter.params
              'toolTip': field.advancedFilter.toolTip

        if advancedFilters.length > 0
          @filterController = new AdvancedFilterController
            filters: advancedFilters

          @listenTo(@filterController, 'change_filter', @changeFilter)

    initialize: ->
      @fetch()

    fetch: =>
      @_mask(true)

      @pendingFetch = @fetchFn(@perPage, @currentPage, @sortArray, @filter)
        .then(@_fetchRespond, @_fetchFailure)
        .always =>
          @fetching = false
          @pendingFetch = null
          if @scheduledNextFetch? then @scheduledNextFetch = null else @_mask(false)

    _fetchRespond: (response) =>
      @setItems(response.records, response.total) if response.records?

    _fetchFailure: =>
      @setItems([], 0, true)

    _scheduleFetch: =>
      ###
      Schedule a fetch.
      If there is no running fetch, the fetch will be scheduled
        to run immediately.
      If there is already a running fetch, the fetch will be scheduled
        to run after that fetch is finished.
      ###
      if @pendingFetch?
          unless @scheduledNextFetch
            @scheduledNextFetch = true
            @pendingFetch.then(() => setTimeout(@fetch, 0))
      else
        setTimeout(@fetch, 0)

    setItems: (items, @totalItems, failure=false) ->
      ###
      For internal use only in this version of the table.
      ###
      @displayItems = []

      for item in items
        @displayItems.push(new BigPhilItem(item, @fields))

      @_scheduleRender(failure)

    _updatePaging: ->
      ###
      Update variables associated with paging.
      ###
      @totalPages = if @totalItems > 0
        Math.ceil(@totalItems / @perPage)
      else
        0

      # Update controllers
      @pagerController.totalPages = @totalPages
      @pagerController.currentPage = @currentPage

    changePage: (page) =>
      @currentPage = page
      @_scheduleFetch()

    changeSort: (field, order, add=false) =>
      ###
      Reset or add sorting to a field.
      This override avoids doing any sorting/display in favor of `_fetch()`.
      ###

      #NOTE: multi sort is not currently supported with server based tables
      if order is 'none'
        @_setSort([])
      else
        @_setSort([{field: field, order: order}])

      @currentPage = 0
      @_scheduleFetch()

    changeFilter: (@filter='') =>
      ###
      Changes the filter on the table
      ###
      @currentPage = 0
      @_scheduleFetch()