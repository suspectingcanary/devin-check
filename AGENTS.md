# devin-check

Repos may use the **devin-check** plugin. It keeps the
check-in helper service running and exposes `/devin-check:doctor` for
on-demand environment checks.

If a machine looks broken (missing tools, dead ssh-agent), run the doctor
first before debugging the repo itself.
