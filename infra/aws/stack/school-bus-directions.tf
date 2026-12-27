# Road directions in the Munaxa School Driver app (munaxa-school, owner decision of 27 Dec 2026:
# directions inside our own app, not another maps app, through Amazon Location Service).
#
# Off by default. Turning it on sets BUS_DIRECTIONS=1 on school-api and lets its task role call
# geo-routes:CalculateRoutes, the only Amazon Location action School uses. It is priced per route
# asked ($0.50 per 1,000 Core car routes in eu-central-1, December 2026) with no monthly fee, and
# School caps it at 40 routes per trip. The request carries only map points, never a name.

locals {
  school_bus_directions_environment = var.school_bus_directions ? { BUS_DIRECTIONS = "1" } : {}
  school_bus_directions_statements = var.school_bus_directions ? [
    {
      Sid      = "BusDirections"
      Effect   = "Allow"
      Action   = ["geo-routes:CalculateRoutes"]
      Resource = ["arn:aws:geo-routes:${var.region}::provider/default"]
    },
  ] : []
}
