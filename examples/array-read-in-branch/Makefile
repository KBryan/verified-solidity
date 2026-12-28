REACH = ../../reach

.PHONY: run
run: compile
	./foundry-test/run.sh
	./algod-test/run.py

.PHONY: compile
compile:
	REACH_DOCKER=0 $(REACH) compile index.rsh
