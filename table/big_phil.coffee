define [
  'app/shared/formatting'
  'app/shared/multisort'
  'app/shared/search'
  'app/shared/session'
  'app/controllers/base'
  'app/controllers/filter_table/big_phil_row'
  'app/controllers/filter_table/big_phil_item'
  'app/controllers/filter_table/column_header'
  'app/controllers/filter_table/filter'
  'app/controllers/filter_table/pager'
  'app/views/filter_table/big_phil'
], (
  Formatting
  Multisort
  Search
  session
  BaseController
  BigPhilRow
  BigPhilItem
  ColumnHeaderController
  FilterController
  PagerController
  FilterTableView
) ->
  class BigPhil extends BaseController
    ###
      A partial list of (currently) unsupported features:
        passing in items in constructor
        grouping
        footers
    ###

    className: 'filter-table' # to piggyback on the FT css rules

    @FIELD_DEFAULTS:
      sortable: true

    @SORT_DEFAULTS:
      order: 'asc'
      force: false
      group: false

    @REPLACEMENTS:
      '<br>': "\n"
      '<br/>': "\n"

    elements:
      'table': 'tableEl'
      'thead tr': 'headerRow'
      'tfoot': 'footerEl'
      '.filter-table-footer': 'tableFooterEl'
      'tbody': 'tbody'
      '.matches': 'matchesEl'
      '.filter': 'filterEl'
      '.pagination': 'pagerEl'
      '.mask': 'maskEl'
      '.loading-indicator': 'loadingIndicatorEl'
      '.csv-data': 'csvDataEl'
      '.csv-download': 'csvDownloadEl'

    perPage: 10
    totalPages: 1
    currentPage: 0
    hideFilter: false
    filter: ''
    hideExport: false
    disablePersist: false  # Prevents previous filter results from hanging around
    hideMatches: false
    rendering: false
    hideHeaders: false

    allowMultiSort: true
    hscroll: true

    zebra: true

    constructor: (options) ->
      # First parse some options that we don't want automagically
      # applied by the spine constructor.
      fields = options.fields
      sortArray = options.sort
      # Delete options so they won't be passed to constructor.
      delete options.fields
      delete options.sort

      super

      @id ?= _.str.slugify(@title)
      @csvFileName ?= _.str.slugify(@title)

      state = @loadState() if @id? and not @disablePersist
      if state?
        sortArray = state.sortArray if state.sortArray?
        @filter = state.filter if state.filter?
        @currentPage = state.currentPage if state.currentPage?

      # Initial values
      @displayItems = []
      @allItems = []
      @rowControllers = []
      @headerControllers = []
      @sortArray = []

      # Init pager.
      @pagerController = new PagerController()
      @listenTo(@pagerController, 'change_page', @changePage)

      # Init filter
      unless @hideFilter
        @filterController = new FilterController
          filter: @filter
          filterPlaceholder: @filterPlaceholder ? 'Filter'

        @listenTo(@filterController, 'change_filter', @changeFilter)

      # Set initial values/data if supplied.
      @_setFields(fields) if fields?
      @_setGroup(groupBy) if groupBy?
      @_setSort(sortArray) if sortArray?

      @listenTo(@, 'data_complete', @render)

    setFields: (fields) ->
      @_setFields(fields)
      @_attachHeaders() unless @hideHeaders
      @refreshElements()

    _setFields: (fields) ->
      ###
      Internal function to set new field configuration.

      `fields` is an array of data objects describing each field, in order.
      ###
      @fields = (_.defaults(field, @constructor.FIELD_DEFAULTS) for field in fields)
      @_renderHeaders() unless @hideHeaders

    _getFieldByName: (name) ->
      _.findWhere(@fields, 'name': name)

    _renderHeaders: =>
      ###
      Pre-renders all header (th) cells and stores their controllers.
      ###
      @_releaseHeaders()

      for field in @fields
        header = new ColumnHeaderController(field: field)
        @listenTo(header, 'sort_change', @changeSort)
        header.render()

        @headerControllers.push(header)

    _attachHeaders: ->
      ###
      Attaches headers to the table.
      ###
      @_detachHeaders()
      @headerRow.append(header.el) for header in @headerControllers

    _detachHeaders: ->
      @headerRow.children('th').detach()

    _update: ->
      # this can be called to refresh the table after a change to @allItems
      @totalItems = @allItems.length
      @changePage(@currentPage)
      @changeFilter(@filter, false)
      @_scheduleRender()

    setItems: (items) ->
      @allItems = []

      for item in items
        @allItems.push(new BigPhilItem(item, @fields)) # the item needs @fields only during construction

      @_update()

    addItem: (item) ->
      @allItems.push(new BigPhilItem(item, @fields))
      @_update()

    getItems: ->
      _.pluck(@allItems, 'item')

    removeItem: (item) ->
      _.remove(@allItems, (i) -> i.item is item)
      @_update()

    _attachFilter: ->
      ###
      Updates the display of the filter controller
      ###
      @filterEl.replaceWith(@filterController?.render())

    changeFilter: (@filter='', resetCurrentPage=true) =>
      ###
      Changes the filter on the table
      ###

      deferred = $.Deferred()

      if @filter isnt ''

        @remaining = @allItems.slice(0)
        @displayItems = []
        doLater = =>
          if @remaining.length is 0
            deferred.resolve()
          else
            chunk = @remaining.splice(0, 10)
            @displayItems = @displayItems.concat((item for item in chunk when Search._compareObjToString(item.getAllFlatValues(@fields), @filter, 0)))
            setTimeout(doLater, 0)
        setTimeout(doLater, 0)
      else
        if @displayItems is @allItems
          return deferred.resolve()
        @displayItems = @allItems
        deferred.resolve()

      doWhenDone = =>
        @totalItems = @displayItems.length
        @_sort()

        @currentPage = 0 if resetCurrentPage
        @_scheduleRender()
        @trigger('change_filter', @filter)

      deferred.then(doWhenDone)

    _scheduleRender: (failure=false)=>
      unless @rendering
        @rendering = true
        setTimeout(@render, 0, failure)

    render: (failure=false) =>

      unless @rendered
        @rendered = true
        @html(FilterTableView(@))
        @tableEl.addClass('table-striped') if @zebra
        @tableEl.wrap('<div class="hscroll"/>') if @hscroll
        @_attachHeaders() unless @hideHeaders
        @_attachFilter()
        @refreshElements()

      else
        # recreate the pager on re-render
        @_recreatePager()

      @_updatePaging()
      @_attachRows()
      @_updatePager()
      @_updateMatches(failure)
      @_updateCsvLink()

      if @totalItems > 0
        @filterEl.show() if not @hideFilter
        @csvDownloadEl.show() if not @hideExport
        @tableEl.show()
        if @hideMatches
          @matchesEl.hide()
        else
          @matchesEl.removeClass('empty')
          @tableFooterEl.removeClass('empty')
      else
        if @filter is '' and not @hideFilter
          @filterEl.hide()
        @csvDownloadEl.hide() if not @hideExport
        @tableEl.hide()
        @matchesEl.show().addClass('empty')
        @tableFooterEl.addClass('empty')

      @_persistState()
      @rendering = false
      @el


    _attachRows: ->
      @_releaseRows()

      relevant = @displayItems.slice(@startIndex, @endIndex)

      @rowControllers = []

      controller = if @rowController? then @rowController else BigPhilRow

      for datum in relevant
        row = new controller(item: datum, fields: @fields)
        @tbody.append(row.render())
        @rowControllers.push(row)

    _releaseRows: ->
      row.release() for row in @rowControllers

    _updateMatches: (failure) ->
        return unless @totalItems?

        if @filter is ''
          word = 'row'
          wordPlural = 'rows'
        else
          word = 'match'
          wordPlural = 'matches'

        if failure
          value = 'Unable to retrieve data.'
        else
          value = switch @totalItems
            when 0 then "(no #{wordPlural})"
            when 1 then "#{@totalItems} #{word}"
            else "#{@totalItems} #{wordPlural}"

        @matchesEl.text(value)

    changePage: (page) =>
      ###
      Flip to the given page and update the display.
      ###
      @currentPage = page
      @_scheduleRender()


    _recreatePager: ->
      @pagerController?.release()
      @pagerController = new PagerController()
      @listenTo(@pagerController, 'change_page', @changePage)

    _updatePager: ->
      ###
      Updates the display of the pager controller
      ###
      @pagerEl.html(@pagerController.render())


    _updatePaging: ->
      ###
      Update variables associated with paging.
      ###
      @totalPages = 0
      if @totalItems > 0
        @totalPages = if @perPage is 0 then 1 else Math.ceil(@totalItems / @perPage)

      @currentPage = if @totalPages is 0 then 0 else Math.min(@currentPage, @totalPages-1)

      @startIndex = @currentPage * @perPage
      @endIndex = if @perPage is 0 then @totalItems else @startIndex + @perPage

      # Update controllers
      @pagerController.totalPages = @totalPages
      @pagerController.currentPage = @currentPage

    _sort: ->
      ###
      Runs the multisort on the internal array of controllers.
      Does not trigger any visual changes itself.
      ###
      return if @sortArray.length is 0
      @displayItems.sort(Multisort.multisortFn(@sortArray))

    setSort: (sortArray) ->
      @_setSort(sortArray)

    _setSort: (@sortArray) ->
      @_updateSort()

    _updateSort: ->
      ###
      * Sets important defaults for the sort objects.
      * Validate sorting array to weed out invalid entries.
      * Updates the column headers to reflect the current sort state.

      Should be called after any change to sorting.
      ###
      @_pruneSort()

      # Set defaults for each sort type.
      @sortArray = (_.defaults(sort, BigPhil.SORT_DEFAULTS) for sort in @sortArray)

      # Assign a compare function to each sort type.
      for sort in @sortArray when not sort.group
        field = @_getFieldByName(sort.field) ? name: sort.field
        sort.sortValueFn = @createSortValueFn(field)
        sort.compareFn = Multisort.compareFn(sort.sortValueFn, sort.order is 'desc', sort.field)

      # Update headers to match current state.
      @_updateHeaderSort()

    _updateHeaderSort: ->
      ###
      Updates the sort arrow status of all the headers.

      To be called any time the state of the sorting options might have
      changed.
      ###
      for header in @headerControllers
        sort = @_getSortByField(header.field.name)
        order = if sort? then sort.order else 'none'
        header.setSortOrder(order)

    changeSort: (field, order, add=false) =>
      ###
      Reset or add sorting to a field.

      `field` (required) is the name of the field by which to sort.

      `order` (required) is one of `none`, `asc`, `desc`. If order
      is `none`, this function will just remove that field's sorting.

      `add`, if true, adds this field to the current sorting instead
      of replacing it. If already sorting by that field, replaces
      the existing sort.
      ###

      if add and @allowMultiSort
        @_addSort(field, order)
      else
        if order is 'none'
          @_setSort([])
        else
          @_setSort([{field: field, order: order}])

      @_sort()
      @currentPage = 0
      @_scheduleRender()
      @trigger('change_sort')

    _removeSort: (field) ->
      for own i, sort of @sortArray when not sort.group
        if sort.field == field
          @sortArray.splice(i, 1)
          break

    _pruneSort: ->
      ###
      Remove any sorting items for fields that don't exist.
      ###
      badSortFields = (sort.field for sort in @sortArray when not sort.force and not @_getFieldByName(sort.field)?)
      @_removeSort(field) for field in badSortFields

    _getSortByField: (field) ->
      _.findWhere(@sortArray, 'field': field)

    createSortValueFn: (field) ->
      ###
      Builds a default value extracting function, using the field object
      passed in.
      ###
      (item) -> item.getSortValue(field.name)

    _updateCsvLink: () ->
      ###
      Generates csv data from field list and sorted rowControllers
      puts csv data into link to server download handler
      ###
      if not @hideExport
        data = []
        row = []
        for field in @fields when not (field.skipExport? and field.skipExport)
          row.push(field.exportLabel ? field.label)
        data.push(row)

        for item in @displayItems
          row = []
          for field in @fields when not (field.skipExport? and field.skipExport)
            row.push(Formatting.cleanCsvData(item.getFlatValue(field.name)))
          data.push(row)

        if session.isIe()
          @csvDownloadEl.off('click')
          @csvDownloadEl.click =>
            iFrame = $('<iframe name="ieCsvDownloadFrame" style="display:none">')
            iFrame.appendTo($('body'));
            iFrame[0].contentWindow.document.open('text/html', 'replace')
            iFrame[0].contentWindow.document.write data.join("\n")
            iFrame[0].contentWindow.document.close()
            iFrame[0].contentWindow.focus()
            iFrame[0].contentWindow.document.execCommand('SaveAs', true, "#{@csvFileName}.csv")
        else
          @csvDownloadEl.attr
            href: window.URL.createObjectURL(new Blob(["#{data.join("\n")}"], {type: 'text/csv'}))
            target: '_blank'
            download: "#{@csvFileName}.csv"
        false

    _releaseHeaders: ->
      header.release() for header in @headerControllers
      @headerControllers = []

    onRelease: =>
      @_persistState()
      @_releaseHeaders()
      @_releaseRows()
      @pagerController.release()
      @filterController?.release()

    _persistState: ->
      unless @disablePersist
        @saveState( _.pick(@, 'filter', 'currentPage', 'sortArray'))

    _mask: (enable) ->
      ###
      Mask the table rows during a fetch to indicate work is happening in the background.
      ###
      fn = () =>
        if @tbody.height() isnt 0 or @tableFooterEl.height() isnt 0
          clearInterval(maskWaiter)
          if enable
            container = if @tbody.height() is 0 then @tableFooterEl else @tbody
            @maskEl.css
              height: container.outerHeight()
              left: container.position().left
              top: container.position().top
              width: container.outerWidth()
            @maskEl.show().fadeTo(300, 0.7)
            @pagerController.setEnabled(false)
          else
            @maskEl.fadeTo 100, 0, =>
              @maskEl.hide()
              @pagerController.setEnabled(true)

      maskWaiter = setInterval(fn, 0)
