' Where the media server sign-ins and Browse art are kept on this Roku: the registry, and the
' digest that names a profile's own section. On their own so the tests can stand a fake registry in
' for them (tests/support/MediaServerFakeRegistry.brs) and run every rule in MediaServerStore.brs.

function msRegistrySection(name as string) as object
    return CreateObject("roRegistrySection", name)
end function

function msRegistryRoot() as object
    return CreateObject("roRegistry")
end function

' A profile's section name part: the MD5 of its identity, so the registry holds no account name.
function msOwnerKey(identity as string) as string
    bytes = CreateObject("roByteArray")
    bytes.fromAsciiString(identity)
    digest = CreateObject("roEVPDigest")
    digest.setup("md5")
    return digest.process(bytes)
end function
