REACH = ../../reach

.PHONY: run
run:
	REACH_DOCKER=0 $(REACH) sol verifier.rsh
	REACH_DOCKER=0 $(REACH) sol index.rsh main
	REACH_DOCKER=0 $(REACH) sol --allow-oversized index.rsh inspect
	./foundry-test/run.sh
