classdef Label < ni.region.Region
	properties (Access = public)
		label			ni.reference.dataset.Label {mustBeScalarOrEmpty}
		include(1,:)	string
		exclude(1,:)	string
	end

	methods
		function this = Label (label, arg)
			arguments
				label				ni.reference.dataset.Label {mustBeScalarOrEmpty}
				arg.Include(1,:)	string = []
				arg.Exclude(1,:)	string = []
				arg.Collapse(1,1)	logical = false
			end

			if isempty(label)
				this(:) = [];
				return;
			end
			this.label = label;
			if isempty(label.map)
				name = label.name;
			else
				name = label.map(1);
			end

			if arg.Collapse
				this.include = arg.Include;
				this.exclude = arg.Exclude;
				this.name = name;
			else
				if isempty(arg.Include)
					arg.Include = string([label.label.name]);
				else
					arg.Include = arg.Include(ismember(arg.Include, string([label.label.name])));
				end
				arg.Include = arg.Include(~ismember(arg.Include, arg.Exclude));
				if isempty(arg.Include)
					this(:) = [];
				else
					this.include = arg.Include(1);
					this.name = name + "." + arg.Include(1);
					for i=2:length(arg.Include)
						this(i) = ni.region.Label(label, Include=arg.Include(i), Collapse=true); %#ok<AGROW>
						this(i).name = this(i).name + "." + arg.Include(i); %#ok<AGROW>
					end
				end
			end
		end
	end

	methods (Access = protected)
		function [weight, value] = applyRegion (this, space)
			if isempty(this.label)
				weight = zeros(1, space.dim);
				value = weight;
			else
				dataset = getDataset(this.label);
				[weight, value] = regionWeights(dataset, space);
				if ~isempty(this.include) || ~isempty(this.exclude)
					labels = [dataset.rows.map.label.name];
					keys = [dataset.rows.map.label.key];
					if ~isempty(this.include)
						idx = ismember(labels, this.include);
						if ~isempty(this.exclude)
							idx(ismember(labels, this.exclude)) = false;
						end
					elseif ~isempty(this.exclude)
						idx = ~ismember(labels, this.exclude);
					end
					mask = ~ismember(value, keys(idx));
					weight(mask) = 0;
				end
				value(weight > 0) = 1;
			end
		end

		function space = defaultSpace (this)
			dataset = getDataset(this.label);
			space = dataset.space;
		end
	end
end