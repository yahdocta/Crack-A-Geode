--!strict
-- Debug chat commands (/cash, /skill, /resetdata). Always allowed in Studio; in live servers only for the place
-- owner (the owning user, or the owner of the owning group) and the extra user ids listed here.

return table.freeze({
	ALLOW_IN_STUDIO = true,
	ALLOW_PLACE_OWNER = true,
	EXTRA_ADMIN_USER_IDS = table.freeze({}) :: { number },
})
