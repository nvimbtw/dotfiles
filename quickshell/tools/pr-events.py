"""Watch changes to the signed-in GitHub user's recently updated pull requests."""
import json
import subprocess
import time

QUERY = """query {
 viewer { login pullRequests(first:100, orderBy:{field:UPDATED_AT,direction:DESC}) {
   nodes { id number url state isDraft createdAt repository { nameWithOwner } }
 } }
}"""


def snapshot():
    result = subprocess.run(["gh", "api", "graphql", "-f", "query=" + QUERY],
                            capture_output=True, check=True, timeout=20)
    viewer = json.loads(result.stdout)["data"]["viewer"]
    return viewer["login"], viewer["pullRequests"]["nodes"]


def events(rows, previous, since):
    for pr in reversed(rows):
        state = pr["state"].lower()
        if state == "open" and pr["isDraft"]:
            state = "draft"
        old = previous.get(pr["id"])
        if old is None and pr["createdAt"] < since or old == state:
            continue
        yield {"label": f'{pr["repository"]["nameWithOwner"]} #{pr["number"]}',
               "operation": "pr-" + state, "url": pr["url"], "failed": False}


def watch():
    previous = {}
    account = None
    delay = 45
    since = ""
    while True:
        started = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        try:
            login, rows = snapshot()
            if login == account:
                for event in events(rows, previous, since):
                    print(json.dumps(event), flush=True)
            account = login
            previous = {pr["id"]: ("draft" if pr["state"] == "OPEN" and pr["isDraft"]
                                   else pr["state"].lower()) for pr in rows}
            since = started
            delay = 45
        except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
            delay = min(delay * 2, 600)
        time.sleep(delay)


if __name__ == "__main__":
    watch()
