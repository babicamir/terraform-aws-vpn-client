"""AWS Client VPN client connect handler.

Allows a connection only when the client certificate's common name belongs to a
client that is currently listed in the module's client list. Removing a name
from the list and applying therefore revokes that client on its next connect.

Client VPN denies the connection whenever this function fails, times out or
returns a malformed response, so every unexpected path here ends in a denial.
"""
import json
import os

CN_PREFIX = os.environ["CN_PREFIX"]
CN_SUFFIX = os.environ["CN_SUFFIX"]

DENIED_MESSAGE = "VPN access for this client certificate has been revoked."


def load_allowed_clients(raw):
    """Return the set of client names from a JSON list of strings."""
    names = json.loads(raw)
    if not isinstance(names, list) or not all(isinstance(name, str) for name in names):
        raise ValueError("ALLOWED_CLIENTS must be a JSON list of client names")
    return frozenset(names)


ALLOWED_CLIENTS = load_allowed_clients(os.environ["ALLOWED_CLIENTS"])


def client_name(common_name):
    """Return the client name encoded in a certificate common name, or None."""
    if not isinstance(common_name, str):
        return None
    if not common_name.startswith(CN_PREFIX) or not common_name.endswith(CN_SUFFIX):
        return None
    name = common_name[len(CN_PREFIX):len(common_name) - len(CN_SUFFIX)]
    return name or None


def handler(event, context):
    common_name = event.get("common-name")
    name = client_name(common_name)
    allow = name is not None and name in ALLOWED_CLIENTS
    print(json.dumps({
        "allow": allow,
        "common-name": common_name,
        "connection-id": event.get("connection-id"),
        "endpoint-id": event.get("endpoint-id"),
        "public-ip": event.get("public-ip"),
    }, default=str))
    return {
        "allow": allow,
        "error-msg-on-denied-connection": "" if allow else DENIED_MESSAGE,
        "posture-compliance-statuses": [],
        "schema-version": "v3",
    }
