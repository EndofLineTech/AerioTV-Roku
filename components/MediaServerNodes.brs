' The nodes the media server screens make: their tasks, the setup dialog and its clock. On their
' own so the tests can stand fake nodes in for them (tests/support/MediaServerFakeNodes.brs) and run
' MediaServerNavigation.brs and MediaServerSetupNavigation.brs off the device.

function msNewNode(kind as string) as object
    return CreateObject("roSGNode", kind)
end function
