classdef Cluster < ni.region.Region & ni.region.internal.Clusterization
	properties (Access = public, Transient)
		dataset			ni.types.Dataset {mustBeScalarOrEmpty}
	end

	methods
		function this = Cluster (dataset, location)
			this = this@ni.region.internal.Clusterization("cluster");
			this.dataset = dataset;
			this.location = location;
			if isempty(this.element)
				this(:) = [];
			else
				D = getDataset(getDataset(this));
				this.name = D.clusterization.cluster(this.element(1)).structure;
			end
		end

		function this = set.dataset (this, dataset)
			this.dataset = getReference(dataset);
			this = computeElement(this);
		end
	end

	methods (Access = protected)
		function dataset = getDataset (this)
			dataset = this.dataset;
		end

		function space = defaultSpace (this)
			space = defaultSpace@ni.region.internal.Clusterization(this);
		end
	end
end