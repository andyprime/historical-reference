define ->
  class Locker extends Spine.Controller
    @ALWAYS_HIDE = ['A', 'I']

    @DEFAULTS =
      method: 'disable'
      message: ''

    @instance = new Locker()

    @clearLocks: ->
      @instance?.release()
      @instance = new Locker()

    @registerLockElements: (controller, elementName, id, options) ->
      @instance._registerElements(controller, elementName, id, options)

    @registerLockWatch: (object, event, ids=event, callbacks=null) ->
      @instance._registerWatch(object, event, ids, callbacks)

    @updateLockStatus: (id, obj, args) ->
      @instance._updateLockStatus(id, obj, args)

    @processLocks: ->
      @instance._processLocks()

    constructor: ->
      super
      @_lockables = {}
      @_lockStatus = {}
      @_lockCallbacks = {}

    _registerElements: (controller, elementName, id, options) ->
      options = _.extend(_.clone(Locker.DEFAULTS), options)

      @_lockables[id] ?= []
      @_lockables[id].push
        parent: controller
        elementName: elementName
        method: options.method
        message: options.message

    _registerWatch: (object, event, ids, callbacks) ->
      unless _.isArray(ids)
        ids = [ids]
        callbacks = [callbacks]
      @listenTo(object, event, _.bind(@_updateLockStatus, @, ids))

      for id, index in ids
        if callbacks[index]?
          @_lockStatus[id] = callbacks[index](object)
          @_lockCallbacks[id] = callbacks[index]
        else
          @_lockStatus[id] ?= false

      @_processLocks()

    _updateLockStatus: (ids, object, eventArgs) ->
      unless _.isArray(ids)
        ids = [ids]
      for id in ids
        if _.isFunction(@_lockCallbacks[id])
          @_lockStatus[id] = @_lockCallbacks[id](object, eventArgs)
        else
          @_lockStatus[id] = eventArgs
      @_processLocks()

    _processLocks: ->
      allElements = []

      toEnable = []
      toDisable = []
      toInvis = []
      toHide = []
      toNotLock = []

      parents = []

      for own id, references of @_lockables
        for ref in references
          if ref.parent not in parents
            ref.parent.refreshElements()
            parents.push(ref.parent)
          elements = ref.parent[ref.elementName].toArray()
          method = ref.method

          if @_lockStatus[id] and method is 'disable'
            for element in elements
              if element.tagName in Locker.ALWAYS_HIDE
                toInvis.push(element)
              else
                $(element).attr('title', ref.message)
                toDisable.push(element)
          else if @_lockStatus[id] and method is 'invisible'
            Array::push.apply(toInvis, elements)
          else if @_lockStatus[id] and method is 'hide'
            Array::push.apply(toHide, elements)
          else if @_lockStatus[id] and method is 'dontLock'
            Array::push.apply(toNotLock, elements)
          else
            Array::push.apply(toEnable, elements)

      toEnable = _.uniq(toEnable)
      toDisable = _.uniq(toDisable)
      toHide = _.uniq(toHide)
      toInvis = _.uniq(toInvis)
      toNotLock = _.uniq(toNotLock)

      toEnable = _.difference(toEnable, toDisable, toHide, toInvis)

      for element in toEnable
        $element = $(element)
        $element.attr('title', '')
        $element.show()
        $element.css('visibility', 'visible')
        @setElementEnabled($element, true)

      for element in toDisable
        $element = if toNotLock then $(element).not(toNotLock) else $(element)
        $element.css('visibility', 'visible')
        $element.show()
        @setElementEnabled($element, false)

      for element in toInvis
        $element = if toNotLock then $(element).not(toNotLock) else $(element)
        $element.css('visibility', 'hidden')

      for element in toHide
        $element = if toNotLock then $(element).not(toNotLock) else $(element)
        $element.hide()

    setElementEnabled: (element, enable) ->
      element.prop('disabled', !enable)
      if enable
        element.removeClass('disabled')
      else
        element.addClass('disabled')
