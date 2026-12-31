classdef (Abstract) Clusterization
	properties (Access = public, AbortSet)
		location(:,3)	double {mustBeReal, mustBeFinite}
	end

	properties (GetAccess = public, SetAccess = private)
		element
	end

	properties (Access = private)
		mode
	end

	methods
		function this = Clusterization (mode)
			arguments
				mode(1,1)		string {mustBeMember(mode, ["cluster","basin"])}
			end

			this.mode = mode;
		end

		function this = set.location (this, location)
			this.location = location;
			this = computeElement(this);
		end

		function this = add (this, region)
			arguments
				this(1,:)		ni.region.internal.Clusterization
				region(1,:)		ni.region.internal.Clusterization
			end

			if isempty(region)
				return;
			end

			for i=1:length(region)
				added = false;
				for j=1:length(this)
					if isequal(getDataset(region(i)), getDataset(this(j)))
						toBeKept = ~ismember(this(j).element, region(i).element);
						toBeAdded = ~ismember(region(i).element, this(j).element);
						this(j).element = [this(j).element(toBeKept), region(i).element(toBeAdded)];
						added = true;
						break;
					end
				end
				if ~added
					this(end+1) = region; %#ok<AGROW>
				end
			end
		end

		function save (this, roiName)
			arguments
				this(1,1)		ni.region.internal.Clusterization
				roiName(1,1)	string = string(missing)
			end

			if isempty(this.element)
				return;
			end
			dataset = getDataset(getDataset(this));
			if this.mode == "cluster"
				save(dataset.clusterization.cluster(this.element), roiName);
			else
				save(dataset.clusterization.basin(this.element), roiName);
			end
		end
	end

	methods (Access = protected, Sealed)
		function this = computeElement (this)
			if isempty(this.location)
				this.element = [];
			else
				dataset = getDataset(getDataset(this));
				if isempty(dataset)
					this.element = [];
				else
					[distance, index] = nearestIndex(dataset, this.location);
					index = index(distance <= 1);
					if this.mode == "cluster"
						mask = dataset.clusterization.clusterMap;
						mask = mask(index);
					else
						mask = dataset.clusterization.basinMap;
						if all(mask(index) == 0) && any(dataset.clusterization.clusterMap(index) > 0)
							j = find(ismember(dataset.clusterization.clusterMap, dataset.clusterization.clusterMap(index)) & mask > 0);
							xyz = getLocation(dataset);
							[~, index] = min(sum((xyz(j,:) - this.location).^2, 2));
							mask = dataset.clusterization.basinMap(j(index));
						else
							mask = mask(index);
						end
					end
					mask(mask == 0) = [];
					this.element = unique(mask);
				end
			end
		end
	end

	methods (Access = protected)
		function [weight, value] = applyRegion (this, space)
			weight = zeros(1, space.dim);
			value = weight;
			if isempty(this.element)
				return;
			end

			dataset = getDataset(getDataset(this));
			if this.mode == "cluster"
				mask = ismember(dataset.clusterization.clusterMap, this.element);
			elseif isscalar(this.element)
				mask = ismember(dataset.clusterization.basinMap, this.element);
			else
				mask = double(ismember(dataset.clusterization.basinMap, this.element));
				geometry = getGeometry(dataset.space);
				for i=1:length(this.element)
					mask = mask + double(dilate(geometry, dataset.clusterization.basinMap == this.element(i)));
				end
				mask = mask > 1 & dataset.clusterization.clusterMap > 0;
			end

			value = double(dataset.data.value());
			if dataset.space == space
				weight = double(mask);
			else
				dataset = ni.dataset.Dataset(dataset.rows, dataset.space, value);
				dataset.mask = mask;
				[weight, value] = regionWeights(dataset, space);
			end
		end

		function space = defaultSpace (this)
			dataset = getDataset(getDataset(this));
			space = dataset.space;
		end
	end

	methods (Access = protected, Abstract)
		dataset = getDataset (this)
	end
end