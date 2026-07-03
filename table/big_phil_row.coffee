define [
  'app/controllers/base'
  'app/controllers/filter_table/cells/default'
], (
  BaseController
  CellController
) ->
  class BigPhilRow extends BaseController
    tag: 'tr'
    rendered: false

    constructor: ->
      super
      @cellControllers = {}

    getCellController: (field) ->
      CellController

    render: =>

      for field in @fields
        value = @item.getCellValue(field.name)

        if @rendered
          cell = @cellControllers[field.name]
          cell.value = value
          cell.render()
        else
          controller = @getCellController(field.name)
          cell = new controller
            item: @item
            field: field
            value: value
            tip: field.tipFn(@) if _.isFunction(field.tipFn)
            options: field.options ? {}

          @cellControllers[field.name] = cell
          @append(cell.render())

      @firstRender() unless @rendered

      @rendered = true

      @el

    firstRender: ->
      # to be used by implementing controllers for one-time kinda activities

    refresh: ->
      @item.setFieldValues(@fields)

    onRelease: =>
      @releaseCells()

    releaseCells: =>
      cell.release() for own fieldName, cell of @cellControllers
      @cellControllers = {}