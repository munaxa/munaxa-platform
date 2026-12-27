# "Draw best route" in the Munaxa School office (munaxa-school, owner decision of 27 Dec 2026):
# the office asks for the best order of a bus route's stops and homes by driving time, through
# Amazon Location Service, and saves it for the drivers.
#
# Off by default. Turning it on sets BUS_ROUTE_PLANNER=1 on school-api and lets its task role call
# geo-routes:OptimizeWaypoints. It is priced per press ($1.50 per 1,000 Advanced requests up to
# about 28 points, $4.00 per 1,000 Premium up to 48, eu-central-1, December 2026) with no monthly
# fee, and School caps it at one press per route every 10 seconds and 100 per school a day. The
# road drawn on the office map uses CalculateRoutes, allowed by school_bus_directions. The request
# carries only map points, never a name.

locals {
  school_bus_route_planner_environment = var.school_bus_route_planner ? { BUS_ROUTE_PLANNER = "1" } : {}
  school_bus_route_planner_statements = var.school_bus_route_planner ? [
    {
      Sid      = "BusRoutePlanner"
      Effect   = "Allow"
      Action   = ["geo-routes:OptimizeWaypoints"]
      Resource = ["arn:aws:geo-routes:${var.region}::provider/default"]
    },
  ] : []
}
