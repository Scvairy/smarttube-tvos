#!/usr/bin/env -S uv run --quiet --script
# /// script
# requires-python = ">=3.10"
# dependencies = ["pyatv==0.18.0", "srptools==1.0.1"]
# ///
"""Switches the Apple TV to another user and back, so an app just installed from the Mac opens with
the current user's data. tvOS ties such an install to the TV's primary user and ties it to the
selected one only when the user changes.

Usage: scripts/rebind-tv-user.py <device-name> <user>   (user: name or ID to end on, as the TV lists it)

Pair once first; the TV shows a PIN and the key is kept in ~/.pyatv.conf:
  uvx --from pyatv==0.18.0 --with srptools==1.0.1 atvremote -n <device-name> --protocol companion pair
(pyatv 0.18.0 cannot pair with srptools 2.)
"""

import asyncio
import sys

import pyatv
from pyatv.const import Protocol
from pyatv.storage.file_storage import FileStorage

SCAN_ATTEMPTS = 6
SWITCH_ATTEMPTS = 3
# tvOS gives apps up to 10 s to move to the new user.
SETTLE_SECONDS = 12


async def find(name, storage):
    """One scan often misses a device that is there."""
    loop = asyncio.get_running_loop()
    for _ in range(SCAN_ATTEMPTS):
        found = await pyatv.scan(loop, timeout=5, protocol=Protocol.Companion, storage=storage)
        for config in found:
            if config.name == name:
                return config
    sys.exit(f"error: no Apple TV named '{name}' on this network")


async def switch(config, storage, user_id):
    """Connects anew each time, so a dropped connection cannot leave the TV on the wrong user."""
    for attempt in range(1, SWITCH_ATTEMPTS + 1):
        try:
            tv = await pyatv.connect(config, asyncio.get_running_loop(), storage=storage)
            try:
                await tv.user_accounts.switch_account(user_id)
                return
            finally:
                await asyncio.gather(*tv.close())
        except Exception as error:
            if attempt == SWITCH_ATTEMPTS:
                raise
            print(f"switching failed ({error!r}), trying again", file=sys.stderr)
            await asyncio.sleep(2)


async def main(name, user):
    storage = FileStorage.default_storage(asyncio.get_running_loop())
    await storage.load()
    config = await find(name, storage)
    if not config.get_service(Protocol.Companion).credentials:
        sys.exit(f"error: not paired with {name}, see the top of this script")

    tv = await pyatv.connect(config, asyncio.get_running_loop(), storage=storage)
    try:
        accounts = await tv.user_accounts.account_list()
    finally:
        await asyncio.gather(*tv.close())

    targets = [account for account in accounts if user in (account.identifier, account.name)]
    if len(targets) != 1:
        listed = "\n".join(f"  {account.name} ({account.identifier})" for account in accounts)
        sys.exit(f"error: no single Apple TV user '{user}' on {name}; it has:\n{listed}")
    target = targets[0].identifier
    other = next((account.identifier for account in accounts if account.identifier != target), None)
    if other is None:
        print(f"{name} has one user, nothing to switch")
        return

    try:
        await switch(config, storage, other)
        await asyncio.sleep(SETTLE_SECONDS)
    finally:
        try:
            await switch(config, storage, target)
        except Exception as error:
            sys.exit(f"error: {name} may still be on the other user, switch in Control Center: {error!r}")
    print(f"Switched {name} to another user and back")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    asyncio.run(main(sys.argv[1], sys.argv[2]))
