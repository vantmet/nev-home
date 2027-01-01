# Home Infrastructure Services

This context covers the media and observability applications managed as part of the home infrastructure.

## Language

**Authentication method**:
How a person proves their identity when accessing an application's management interface. This is separate from whether authentication is required for a request.
_Avoid_: Authentication requirement

**Forms login**:
The built-in username-and-password sign-in page for an application's management interface.
_Avoid_: API key authentication

**Authentication requirement**:
The policy that determines which requests to an application must authenticate.
_Avoid_: Authentication method

**API key**:
A credential used by software integrations to access an application's API; it is distinct from a person's interactive login.
_Avoid_: Login password

**Grafana instance state**:
The persistent application data managed by Grafana, including accounts, data sources, dashboards, alerting rules, and annotations.
_Avoid_: Grafana config

**Home Assistant metrics token**:
A credential that authorizes monitoring clients to read metrics exposed by Home Assistant.
_Avoid_: HA bearer token

**Stack service**:
A media or observability application operated as part of the home infrastructure, rather than a separate workload on the same host.
