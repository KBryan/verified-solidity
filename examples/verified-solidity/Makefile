REACH = ../../reach

.PHONY: run
run:
	REACH_DOCKER=0 $(REACH) sol index.rsh
	./foundry-test/run.sh

# Optional, and slow the first time; see cross-check/README.md
.PHONY: cross-check
cross-check:
	./cross-check/run.sh
