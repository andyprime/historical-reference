# Element control across complex interfaces

### Problem

As the portal project's code base expanded into more complex control interfaces for virtual assets the team started to run into more and more hiccups during code review and testing where overlapping state or status was creating incorrect element visibility or disabling. This is a relatively solved problem for modern frameworks but at the time there was nothing immediately available that could handle some of our control heavy pages like the detail screen for a virtual machine which had over 50 controlled elements across 10 subsections any of which may or may not be visible and controlled by half a dozen power or permission states. Eventually this caused enough headaches that we prioritized a new feature to design a unified tool for managing 

### Solution

Having already written a few modules to extend the feature set of our front end framework I was the most familiar with its intricacies and was well positioned to take on the feature. Building a tool for the rest of the team to simplify their code meant that my main priority was building this tool entirely from the perspective of the calling code, an intuitive metaphor that was straightforward to execute on was more important than an extensive list of options.

After a review of the existing solutions already in the application it was clear that you could reduce any given state to be managed to:
- A set of framework elements to be controlled
- A specific DOM event which is fired when our relevant state changes
- A callback that deterministically specifies the elements' controlled state

So any individual use of the tool could be a simple two or three line block by uniting all three elements with a unique identifier string, like this example:

```
    deleteLockId = "nic_deleteCheck_#{@item.vm.id}_#{@item.nic.id}"
    Locker.registerLockElements(@, 'deleteButton', deleteLockId, {message: Constants.NIC_DELETE_DISABLED_TITLE})
    Locker.registerLockWatch(@item.vm, 'update', deleteLockId, => @_determineNicState())
```

The register functions could even take arrays to avoid bulk repetition on busier pages like the aforementioned VM detail:

```
    updateIds = []
    updateCallbacks = []
    for action in Constants.VM_ACTION_LIST
        property = "#{action}Button"
        if @[property]?
            id = "#{action}ActionCheck"
            Locker.registerLockElements(@, property, id, {message: VmDetail.ACTION_MSG_MAP[action]})
            updateIds.push(id)
            updateCallbacks.push(_.partial(@_actionOk, action))

        availableActions = @vm.getAvailableActions()
        for own group of VmDetail.GROUP_ACTION_MAP
            id = "#{group}ActionCheck"
            Locker.registerLockElements(@, group, id)
            updateIds.push(id)
            updateCallbacks.push(_.partial(@_groupActionOk, group))

    Locker.registerLockWatch(@vm, 'update', updateIds, updateCallbacks)
```

All of this ease meant that the behind the scenes code had to be pretty diligent. Registered event listeners updated internal status indexes but the real work was being done in the `_processLocks` function which had to very carefully collate and cross reference all element blocks and statuses and then update each of those elements only single time since to keep DOM updates to a minimum (the events that triggered the locking mechanism will frequently be triggering other, competing, DOM updates).


### Thoughts

A little corny, but this tool was successful enough that my boss worked up a little award certificate after it was committed. There were a handful of edge case fixes and option additions but broadly speaking this tool carried on for the rest of the front end's lifespan and was appreciated by the team. 

My only thoughts for refinement were to experiment with breaking up the main processing call into a pair of functions handling the collating and updating separately to avoid monopolizing the single Javascript execution thread for too long but ultimately the tool as-is performed more than well enough even on our pages with the most controlled elements so it was never something we had to examine.
